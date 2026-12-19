#!/usr/bin/env python3
"""Discover and run Havenline Level 1 headless scripts."""
import argparse
from collections import Counter
from dataclasses import asdict, dataclass
from datetime import date
from fnmatch import fnmatchcase
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import tempfile
import threading
import time
from xml.etree import ElementTree as ET

KINDS = ("PASS", "FAIL", "ENGINE_ERROR", "TIMEOUT", "QUARANTINED", "SKIPPED")
ERROR = re.compile(r"^(?:ERROR:|SCRIPT ERROR|Parse Error)")
ANSI = re.compile(r"\x1b\[[0-9;]*m")
EXTENDS = re.compile(r'^\s*extends\s+(?:"([^"]+)"|([A-Za-z_]\w*))', re.M)
DEFAULT_TIMEOUT = 240
# This stress case commits 2,500 real refinery batches (Truck-Access native runner).
SUITE_TIMEOUTS = {"tests/qa_player_carry_capacity.gd": 1800}
PROJECT = Path(__file__).resolve().parents[3] / "HavenlineLevel1"
MANIFEST = Path(__file__).with_name("suite_manifest.json")


# Each group starts with a new guarded profile. Consecutive phases in that
# group share its files across real engine restarts. Fixtures are copied once.
ARCHIVE = "../Docs/QA/Truck-Access-2026-11-27/Source/Fixtures/"
PAID = ARCHIVE + "Build8-paid-workshops.json"
SETTLED = ARCHIVE + "Build9-settled.json"
FLYING = ARCHIVE + "Build9-raw-in-flight.json"
CASH = "../Docs/QA/Connected-Camp-2026-11-27/Conveyors/Fixtures/Before-customer-two.json"


@dataclass(frozen=True)
class Scenario:
    modes: tuple = ("",)
    fixture: str | None = None
    marked: bool = True


# Seed 259 also exercises the mixer regression seen in the original soak.
# The pre-seeding east-gate failure did not record its random state.
GATE_SEEDS = (1, 2, 3, 7, 11, 17, 23, 31, 37, 47, 59, 71, 89, 101, 127, 149,
              173, 197, 223, 251, 259, 277, 307, 337, 367, 397, 431, 463, 499, 2001, 2237, 2500)

GATE_CORNER_SUITE = "tests/qa_gate_corner_controls.gd"

SCENARIOS = {
    "tests/qa_save_compat.gd": [Scenario()],
    GATE_CORNER_SUITE: [Scenario((f"--seed={seed}",)) for seed in GATE_SEEDS],
    "qa_field_auto_gates.gd": [Scenario()],
    "qa_field_survivor.gd": [Scenario()],
    "qa_field_purchase_scene.gd": [Scenario(("", "--native-resume-final"), marked=False),
                                   Scenario(("--house-partial-write", "--house-partial-read"), marked=False)],
    "tests/qa_build_offer_route.gd": [Scenario(("--plot6-start", "--plot6-resume", "--plot6-end"))],
    "tests/qa_camp_layout.gd": [
        Scenario(("", "--layout-cold")), Scenario(("--layout-tier",)),
        Scenario(("--layout-l2", "--layout-cold-l2")),
    ],
    "tests/qa_connected_camp_lines.gd": [
        Scenario(("--connection=graph",), FLYING),
        Scenario(("--connection=pressure",), SETTLED),
        Scenario(("--connection=relocate", "--connection=reconnect"), FLYING),
        Scenario(("--connection=legacy",), ARCHIVE + "Build9-serial-upgrade-in-flight.json")],
    "tests/qa_conveyor_cash_retry.gd": [Scenario(("--lock", "--retry"), CASH)],
    "tests/qa_field_market.gd": [Scenario(fixture=PAID)],
    "tests/qa_level1_completion.gd": [
        Scenario(tuple("--settlement-qa=" + mode for mode in (
            "ledger-edges", "legacy", "layout", "plot-partial", "claim",
            "delivery-interrupted", "load-cooker", "cook-interrupted", "cook", "pickup-roast",
            "interrupted", "serve", "machines-and-owl", "handoff-interrupted", "handoff", "second-launch"))),
        Scenario(("--settlement-qa=campaign-exit",))],
    "tests/qa_paid_conveyors.gd": [
        Scenario(tuple("--conveyor=" + mode for mode in ("initial", "interrupt", "finish", "cold")), PAID),
        Scenario(("--conveyor=growth",), ARCHIVE + "Build8-cooker-only.json")],
    "tests/qa_paid_workshops.gd": [Scenario(("", "--machine-reopen"))],
    "tests/qa_personal_goods.gd": [
        Scenario(("--personal-goods=manual", "--personal-goods=cold"), PAID),
        Scenario(("--personal-goods=connected",), SETTLED), Scenario(("--personal-goods=bulk",), PAID)],
    "tests/qa_receiving_table.gd": [Scenario(("", "--receiver=cold"), "tests/fixtures/camp_hud_paid.json")],
    "tests/qa_save_corruption_matrix.gd": [Scenario()],
    "tests/qa_save_fuzz.gd": [Scenario()],
    "tests/qa_save_migrations.gd": [Scenario()],
    "tests/qa_shelf_walk.gd": [
        Scenario(("--walk-shelf=full",), PAID), Scenario(("--walk-shelf=money", "--walk-shelf=cold"), SETTLED),
        Scenario(("--walk-shelf=starter",), ARCHIVE + "Build10-earned-opening.json")],
    "tests/qa_storage_stream.gd": [Scenario()],
    "tests/qa_unattended_lines.gd": [
        Scenario(("--automation=stock", "--automation=cold"), ARCHIVE + "Serial-food-fresh-purchase.json"),
        Scenario(("--automation=supply",), PAID)],
    "tests/qa_workshop_floor_access.gd": [
        Scenario(("--walk-forester",), SETTLED), Scenario(fixture=SETTLED), Scenario(fixture=PAID)],
    "tests/qa_workshop_handoff.gd": [Scenario(fixture=PAID)],
    "tests/test_active_receiver_independent.gd": [Scenario()],
    "tests/test_private_persistence.gd": [Scenario()],
    "tests/test_receiver_adapter.gd": [Scenario(("", "--read-paid"))],
}


@dataclass
class Result:
    path: str
    status: str
    raw_status: str
    reason: str
    exit_code: int | None
    seconds: float
    log: str
    unexpected: bool


def entry_status(project, path, seen=()):
    if path in seen:
        return "cyclic extends chain"
    script = project / path
    if not script.is_file():
        return f"missing parent {path}"
    match = EXTENDS.search(script.read_text(encoding="utf-8-sig"))
    if match is None:
        return "no extends declaration"
    resource, parent = match.groups()
    if parent == "SceneTree":
        return None
    if parent is not None:
        return f"extends {parent}, not SceneTree"
    if resource.startswith("res://"):
        target = project / resource.removeprefix("res://")
    elif Path(resource).is_absolute():
        return f"parent outside the project: {resource}"
    else:
        target = script.parent / resource
    canonical = target.resolve()
    if not canonical.is_relative_to(project):
        return f"parent outside the project: {resource}"
    return entry_status(project, canonical.relative_to(project).as_posix(), (*seen, path))


def discover(project):
    candidates = {*project.glob("qa_*.gd"), *(project / "tests").glob("qa_*.gd"),
                  *(project / "tests").glob("test_*.gd")}
    entries, excluded = [], {}
    for script in sorted(candidates):
        path = script.relative_to(project).as_posix()
        reason = entry_status(project, path)
        if reason is None:
            entries.append(path)
        else:
            excluded[path] = reason
    for helper in sorted((project / "tests").glob("*.gd")):
        if helper not in candidates and (
            helper.name.startswith("fixture_") or helper.stem.endswith("_profile")
            or helper.stem.endswith("_route") or helper.stem.endswith("_route_reload")
        ):
            excluded[helper.relative_to(project).as_posix()] = "fixture or route helper outside suite patterns"
    return entries, excluded


def suite_scenarios(path, shard=(1, 1)):
    scenarios = SCENARIOS.get(path, [Scenario(marked=False)])
    if path != GATE_CORNER_SUITE:
        return scenarios
    index, count = shard
    # Split the existing 32 profiles, not the cases or assertions within
    # each profile. Independent jobs emit their own logs and grade every seed.
    return [scenario for i, scenario in enumerate(scenarios) if i % count == index - 1]


def shard_member(path, shard):
    if path == GATE_CORNER_SUITE:
        return bool(suite_scenarios(path, shard))
    index, count = shard
    slot = int.from_bytes(hashlib.sha256(path.encode()).digest()[:8], "big") % count
    return slot == index - 1


def parse_shard(value):
    try:
        index, count = map(int, value.split("/"))
        if 1 <= index <= count:
            return index, count
    except ValueError:
        pass
    raise argparse.ArgumentTypeError("shard must be I/N with 1 <= I <= N")


def load_manifest(path, suites):
    entries = json.loads(path.read_text())["entries"]
    if not isinstance(entries, dict):
        raise ValueError("manifest entries must be a map")
    for suite, entry in entries.items():
        if suite not in suites:
            raise ValueError(f"manifest entry has no runnable suite: {suite}")
        if entry.get("status") not in ("expected_fail", "timeout_override", "retired_preview", "required"):
            raise ValueError(f"invalid manifest status for {suite}")
        if not isinstance(entry.get("reason"), str) or not entry["reason"].strip():
            raise ValueError(f"missing reason for {suite}")
        if type(entry.get("owner_pr")) is not int or entry["owner_pr"] <= 0:
            raise ValueError(f"missing owner PR for {suite}")
        if entry["status"] == "expected_fail":
            if entry.get("category") not in ("A", "B", "C", "D", "E"):
                raise ValueError(f"missing triage category for {suite}")
            if not all(isinstance(entry.get(k), str) and entry[k].strip()
                       for k in ("phase", "diagnostic")):
                raise ValueError(f"missing expected phase or diagnostic for {suite}")
        date.fromisoformat(entry.get("added_date", ""))
        timeout = entry.get("timeout_seconds", DEFAULT_TIMEOUT)
        if type(timeout) is not int or timeout <= 0 or (
            entry["status"] == "timeout_override" and "timeout_seconds" not in entry
        ):
            raise ValueError(f"invalid timeout for {suite}")
    return entries


def isolated_environment(private):
    env = {key: os.environ[key] for key in ("PATH", "GODOT_BIN") if key in os.environ}
    for key, name in (
        ("HOME", "home"), ("XDG_CONFIG_HOME", "config"), ("XDG_DATA_HOME", "data"),
        ("XDG_CACHE_HOME", "cache"), ("TMPDIR", "tmp"), ("TMP", "tmp"), ("TEMP", "tmp"),
    ):
        directory = private / name
        directory.mkdir(exist_ok=True)
        env[key] = str(directory)
    return env


def classify(log, code, timed_out, timeout):
    first_engine = first_failure = first_text = ""
    decoder = json.JSONDecoder()
    with log.open(encoding="utf-8", errors="replace") as contents:
        for line in contents:
            line = ANSI.sub("", line.rstrip())
            if not first_text and line and not line.startswith("Godot Engine "):
                first_text = line
            if not first_engine and ERROR.match(line):
                first_engine = line
            if not first_failure and "{" in line:
                try:
                    value, _ = decoder.raw_decode(line[line.index("{"):])
                except ValueError:
                    continue
                if isinstance(value, dict) and isinstance(value.get("failures"), list) and value["failures"]:
                    first_failure = line
    if code or first_failure:
        return "FAIL", first_failure or first_engine or first_text or f"Godot exited {code}"
    if timed_out:
        return "TIMEOUT", first_engine or f"Exceeded {timeout} seconds"
    if first_engine:
        return "ENGINE_ERROR", first_engine
    return "PASS", ""


def stop_process(process):
    if os.name == "posix":
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
    else:
        process.kill()


def capture_parse_failure(process, contents):
    # An uncompilable SceneTree can leave Godot's main loop running forever.
    # Keep its actual diagnostic and terminate only after a real parser error.
    with process.stdout as stream:
        for line in stream:
            contents.write(line)
            if line.startswith(b"SCRIPT ERROR: Parse Error:") and process.poll() is None:
                stop_process(process)


def run_phase(command, project, env, contents, timeout, watch_parser=False):
    with subprocess.Popen(command, cwd=project, env=env,
                          stdout=subprocess.PIPE if watch_parser else contents,
                          stderr=subprocess.STDOUT, start_new_session=os.name == "posix") as process:
        observer = None
        if watch_parser:
            observer = threading.Thread(target=capture_parse_failure, args=(process, contents))
            observer.start()
        try:
            return process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            stop_process(process)
            process.wait()
            return None
        finally:
            if observer:
                observer.join()


def matches_quarantine(entry, phase, detail, code, log):
    if code is None or phase != entry.get("phase") or detail != entry.get("diagnostic"):
        return False
    if detail.startswith("SCRIPT ERROR: Parse Error:"):
        return True  # This phase could not compile; no runtime checks were reached.
    if code not in (0, 1):
        return False  # A crash or abnormal exit is a separate failure.
    # A second failing assertion must still fail the gate, even in the same phase.
    with log.open(encoding="utf-8", errors="replace") as lines:
        for line in lines:
            line = ANSI.sub("", line.rstrip())
            if ERROR.match(line) and line != detail:
                return False
            if '"failures"' in line and "{" in line:
                try:
                    data, _ = json.JSONDecoder().raw_decode(line[line.index("{"):])
                except ValueError:
                    continue
                failures = data.get("failures") if isinstance(data, dict) else None
                if isinstance(failures, list) and any("ERROR: " + str(item) != detail for item in failures):
                    return False
    return True


def run_suite(project, path, godot, output, entry, shard=(1, 1)):
    if entry.get("status") == "retired_preview":
        return Result(path, "SKIPPED", "SKIPPED", entry["reason"], None, 0.0, "", False)
    log = output / (path + ".log")
    log.parent.mkdir(parents=True, exist_ok=True)
    log.write_bytes(b"")
    timeout = entry.get("timeout_seconds", SUITE_TIMEOUTS.get(path, DEFAULT_TIMEOUT))
    started = time.monotonic()
    raw_status, reason, code = "PASS", "", 0
    expected_fail = entry.get("status") == "expected_fail"
    timeout_override = entry.get("status") == "timeout_override"
    unexpected_failure = False
    watch_parser = expected_fail and entry.get("diagnostic", "").startswith("SCRIPT ERROR: Parse Error:")
    for scenario in suite_scenarios(path, shard):
        with tempfile.TemporaryDirectory(prefix="havenline-l1-v3-suite-", dir="/tmp") as directory:
            private = Path(directory)
            env = isolated_environment(private)
            if scenario.marked:
                (private / "L1-DISPOSABLE").write_text("HAVENLINE-ALFRED-V3-DISPOSABLE\n")
            if scenario.fixture:
                try:
                    shutil.copyfile(project / scenario.fixture, private / "field-inventory-v1.json")
                except OSError as error:
                    detail = f"Could not stage fixture {scenario.fixture}: {error}"
                    with log.open("a") as combined:
                        combined.write(detail + "\n")
                    if not unexpected_failure:
                        raw_status, reason, code = "FAIL", detail, None
                    unexpected_failure = True
                    continue
            for mode in scenario.modes:
                command = [godot, "--headless", "--fixed-fps", "60", "--audio-driver", "Dummy",
                           "--path", str(project), "--script", f"res://{path}"]
                args = ["--l1-disposable-profile=" + directory] if scenario.marked else []
                if mode:
                    args.append(mode)
                if args:
                    command.extend(["--", *args])
                phase_log = private / "godot.log"
                with phase_log.open("wb") as contents:
                    phase_code = run_phase(command, project, env, contents, timeout, watch_parser)
                status, detail = classify(phase_log, phase_code, phase_code is None, timeout)
                with log.open("ab") as combined, phase_log.open("rb") as phase:
                    label = mode or "default"
                    header = f"=== {label} | {scenario.fixture or 'no seed fixture'} ===\n"
                    combined.write(header.encode())
                    shutil.copyfileobj(phase, combined)
                    combined.write(f"\n=== {label} | {status} | exit {phase_code} ===\n".encode())
                if status != "PASS":
                    known = expected_fail and matches_quarantine(entry, label, detail, phase_code, phase_log)
                    if timeout_override and status == "TIMEOUT":
                        known = classify(phase_log, 0, False, timeout)[0] == "PASS"
                    if raw_status == "PASS" or (not known and not unexpected_failure):
                        raw_status, reason, code = status, f"{label}: {detail}", phase_code
                    unexpected_failure |= not known
    if expected_fail and raw_status == "PASS":
        reason = "Expected failure now passes. Remove its manifest entry."
    status = "QUARANTINED" if not unexpected_failure and raw_status != "PASS" else raw_status
    unexpected = (expected_fail and raw_status == "PASS") or status not in ("PASS", "QUARANTINED")
    return Result(path, status, raw_status, reason, code, round(time.monotonic() - started, 3),
                  log.relative_to(output).as_posix(), unexpected)


def write_junit(path, results):
    counts = Counter(row.status for row in results)
    suite = ET.Element("testsuite", name="Havenline Level 1", tests=str(len(results)),
                       failures=str(sum(row.unexpected for row in results)),
                       skipped=str(counts["QUARANTINED"] + counts["SKIPPED"]))
    for row in results:
        case = ET.SubElement(suite, "testcase", name=row.path, time=str(row.seconds))
        if row.unexpected:
            ET.SubElement(case, "failure", message=row.reason, type=row.raw_status).text = row.log
        elif row.status in ("QUARANTINED", "SKIPPED"):
            ET.SubElement(case, "skipped", message=row.reason)
    path.parent.mkdir(parents=True, exist_ok=True)
    ET.ElementTree(suite).write(path, encoding="utf-8", xml_declaration=True)


def is_save_compat(path):
    return path == "qa_field_purchase_scene.gd" or path.startswith("tests/qa_save_compat")


def save_compat_report(output, results):
    """Keep evidence with each shard's logs, excluding logs from prior invocations."""
    cases = []
    for row in results:
        purchase = row.path == "qa_field_purchase_scene.gd"
        if not is_save_compat(row.path):
            continue
        before = len(cases)
        for line in (output / row.log).read_text(errors="replace").splitlines():
            if line.startswith("COMPAT "):
                cases.append(json.loads(line.removeprefix("COMPAT ")))
            phase = re.fullmatch(r"=== (.+?) \| (\w+) \| exit (.+) ===", line)
            if purchase and phase:
                cases.append(dict(case="purchase " + phase[1], fixture="native profile",
                                  outcome=phase[2], passed=phase[2] == "PASS"))
        if before == len(cases) or row.raw_status != "PASS":
            cases.append(dict(case=row.path, fixture=row.log, outcome=row.raw_status, passed=False))
    if not cases:
        return
    output.joinpath("save-compat.json").write_text(json.dumps(cases, indent=2) + "\n")
    lines = ["# Save compatibility", "", "| Case | Fixture | Outcome | Result |", "|---|---|---|---|"]
    for case in cases:
        status = "PASS" if case["passed"] else "FAIL"
        if case.get("finding"):
            status += " (recovery gap)"
        fields = [case["case"], case["fixture"], case["outcome"], status]
        lines.append("| " + " | ".join(str(v).replace("|", "&#124;") for v in fields) + " |")
    output.joinpath("save-compat.md").write_text("\n".join(lines) + "\n")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=PROJECT, help="path to HavenlineLevel1")
    parser.add_argument("--manifest", type=Path, default=MANIFEST)
    parser.add_argument("--out", type=Path, default=Path("level1-suite-results"))
    subset = parser.add_mutually_exclusive_group()
    subset.add_argument("--only", metavar="GLOB")
    subset.add_argument("--save-compat", action="store_true",
                        help="run save compatibility and every purchase phase together")
    parser.add_argument("--shard", type=parse_shard, default=(1, 1))
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--junit", type=Path)
    parser.add_argument("--json", type=Path)
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    args = parser.parse_args(argv)
    project = args.project.resolve()
    if not (project / "project.godot").is_file():
        parser.error(f"project.godot missing from {project}")
    suites, excluded = discover(project)
    try:
        manifest = load_manifest(args.manifest, suites)
    except (OSError, ValueError, KeyError, TypeError) as error:
        parser.error(f"invalid suite manifest: {error}")
    selected = [p for p in suites if (not args.only or fnmatchcase(p, args.only))
                and (not args.save_compat or is_save_compat(p)) and shard_member(p, args.shard)]
    if args.list:
        for path in selected:
            entry = manifest.get(path, {})
            if entry.get("status") == "retired_preview":
                print(f"SKIPPED  {path} ({entry['reason']})")
            else:
                print(f"RUN      {path}")
        for path, reason in excluded.items():
            print(f"EXCLUDED {path} ({reason})")
        return 0
    godot = shutil.which(args.godot)
    if not godot:
        parser.error("Godot executable not found")
    godot = str(Path(godot).absolute())
    results = []
    print(f"{'status':13} {'seconds':>8}  suite", flush=True)
    for path in selected:
        row = run_suite(project, path, godot, args.out, manifest.get(path, {}), args.shard)
        results.append(row)
        marker = " (unexpected)" if row.unexpected else ""
        print(f"{row.status:13} {row.seconds:8.2f}  {row.path}{marker}", flush=True)
    save_compat_report(args.out, results)
    counts = {kind: sum(row.status == kind for row in results) for kind in KINDS}
    report = {"counts": counts, "total": len(results), "excluded": excluded,
              "unexpected": sum(row.unexpected for row in results),
              "results": [asdict(row) for row in results]}
    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(json.dumps(report, indent=2) + "\n")
    if args.junit:
        write_junit(args.junit, results)
    print(f"passed {counts['PASS']}, failed {counts['FAIL']}, engine_error {counts['ENGINE_ERROR']}, "
          f"timeout {counts['TIMEOUT']}, quarantined {counts['QUARANTINED']}, skipped {counts['SKIPPED']}, total {len(results)}")
    return int(report["unexpected"] > 0)


if __name__ == "__main__":
    raise SystemExit(main())

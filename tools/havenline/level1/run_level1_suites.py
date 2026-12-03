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
import time
from xml.etree import ElementTree as ET

KINDS = ("PASS", "FAIL", "ENGINE_ERROR", "TIMEOUT", "QUARANTINED")
ERROR = re.compile(r"^(?:ERROR:|SCRIPT ERROR|Parse Error)")
ANSI = re.compile(r"\x1b\[[0-9;]*m")
EXTENDS = re.compile(r'^\s*extends\s+(?:"([^"]+)"|([A-Za-z_]\w*))', re.M)
DEFAULT_TIMEOUT = 240
PROJECT = Path(__file__).resolve().parents[3] / "HavenlineLevel1"
MANIFEST = Path(__file__).with_name("suite_manifest.json")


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


def shard_member(path, shard):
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
        if entry.get("status") not in ("expected_fail", "timeout_override"):
            raise ValueError(f"invalid manifest status for {suite}")
        if not isinstance(entry.get("reason"), str) or not entry["reason"].strip():
            raise ValueError(f"missing reason for {suite}")
        if type(entry.get("owner_pr")) is not int or entry["owner_pr"] <= 0:
            raise ValueError(f"missing owner PR for {suite}")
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


def run_suite(project, path, godot, output, entry):
    log = output / (path + ".log")
    log.parent.mkdir(parents=True, exist_ok=True)
    command = [godot, "--headless", "--fixed-fps", "60", "--audio-driver", "Dummy",
               "--path", str(project), "--script", f"res://{path}"]
    timeout = entry.get("timeout_seconds", DEFAULT_TIMEOUT)
    started = time.monotonic()
    timed_out = False
    with tempfile.TemporaryDirectory(prefix="havenline-level1-") as private, log.open("wb") as contents:
        with subprocess.Popen(command, cwd=project, env=isolated_environment(Path(private)),
                              stdout=contents, stderr=subprocess.STDOUT,
                              start_new_session=os.name == "posix") as process:
            try:
                process.wait(timeout=timeout)
            except subprocess.TimeoutExpired:
                timed_out = True
                if os.name == "posix":
                    try:
                        os.killpg(process.pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
                else:
                    process.kill()
                process.wait()
    code = None if timed_out else process.returncode
    raw_status, reason = classify(log, code, timed_out, timeout)
    expected_fail = entry.get("status") == "expected_fail"
    if expected_fail and raw_status == "PASS":
        reason = "Expected failure now passes. Remove its manifest entry."
    accepted_timeout = (entry.get("status") == "timeout_override" and raw_status == "TIMEOUT"
                        and classify(log, 0, False, timeout)[0] == "PASS")
    failed_before_deadline = timed_out and raw_status == "FAIL"
    quarantined = (expected_fail and raw_status != "PASS" and not failed_before_deadline) or accepted_timeout
    status = "QUARANTINED" if quarantined else raw_status
    unexpected = (expected_fail and raw_status == "PASS") or status not in ("PASS", "QUARANTINED")
    return Result(path, status, raw_status, reason, code, round(time.monotonic() - started, 3),
                  log.relative_to(output).as_posix(), unexpected)


def write_junit(path, results):
    counts = Counter(row.status for row in results)
    suite = ET.Element("testsuite", name="Havenline Level 1", tests=str(len(results)),
                       failures=str(sum(row.unexpected for row in results)),
                       skipped=str(counts["QUARANTINED"]))
    for row in results:
        case = ET.SubElement(suite, "testcase", name=row.path, time=str(row.seconds))
        if row.unexpected:
            ET.SubElement(case, "failure", message=row.reason, type=row.raw_status).text = row.log
        elif row.status == "QUARANTINED":
            ET.SubElement(case, "skipped", message=row.reason)
    path.parent.mkdir(parents=True, exist_ok=True)
    ET.ElementTree(suite).write(path, encoding="utf-8", xml_declaration=True)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=PROJECT, help="path to HavenlineLevel1")
    parser.add_argument("--manifest", type=Path, default=MANIFEST)
    parser.add_argument("--out", type=Path, default=Path("level1-suite-results"))
    parser.add_argument("--only", metavar="GLOB")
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
                and shard_member(p, args.shard)]
    if args.list:
        for path in selected:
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
        row = run_suite(project, path, godot, args.out, manifest.get(path, {}))
        results.append(row)
        marker = " (unexpected)" if row.unexpected else ""
        print(f"{row.status:13} {row.seconds:8.2f}  {row.path}{marker}", flush=True)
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
          f"timeout {counts['TIMEOUT']}, quarantined {counts['QUARANTINED']}, total {len(results)}")
    return int(report["unexpected"] > 0)


if __name__ == "__main__":
    raise SystemExit(main())

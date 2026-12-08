#!/usr/bin/env python3
"""Measure the shipping field route with a software GL context and compare the reports."""
import argparse
from collections import Counter
import hashlib
import itertools
import json
import math
import os
from pathlib import Path
import platform
import re
import shutil
import signal
import statistics
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[2] / "HavenlineLevel1"
SCRIPT = "res://tests/perf_profile_level.gd"
PRESETS = ("Ultra", "High", "Low")
SCENARIOS = ("opening", "paid-camp")
SCREENS = {"cover": (1080, 2520), "inner": (1968, 2184)}
ABSOLUTE = (
    "draw_calls", "primitives", "objects", "nodes", "orphan_nodes",
    "process_ms", "physics_process_ms", "physics_active_objects", "collision_pairs",
    "texture_bytes", "buffer_bytes", "video_bytes", "static_peak_bytes",
)
WALL = ("wall_p50_ms", "wall_p95_ms", "wall_p99_ms", "wall_max_ms")
METRICS = ABSOLUTE + WALL
ENGINE_ERROR = re.compile(r"^(?:ERROR:|SCRIPT ERROR|Parse Error)", re.MULTILINE)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def number(value):
    return type(value) in (int, float) and math.isfinite(value) and value >= 0


def private_env(home, executable_dir=None):
    # xvfb-run creates DISPLAY/XAUTHORITY itself. Never forward the caller's environment.
    path = str(executable_dir) + os.pathsep + os.defpath if executable_dir else os.defpath
    return {"PATH": path, "HOME": str(home), "LANG": "C.UTF-8",
            "XDG_CONFIG_HOME": str(home / "config"), "XDG_DATA_HOME": str(home / "data"),
            "XDG_CACHE_HOME": str(home / "cache"), "TMPDIR": str(home),
            "GODOT_SILENCE_ROOT_WARNING": "1", "LIBGL_ALWAYS_SOFTWARE": "1",
            "GALLIUM_DRIVER": "llvmpipe", "LP_NUM_THREADS": "4", "OMP_NUM_THREADS": "1"}


# Emit fixed categories and actual stack-file basenames only. Child stdout may include
# save content, host paths or URLs and must never be forwarded into CI artifacts.
ERROR_CLASSES = (
    ("wrong-rid-type", r"wrong.{0,20}rid|rid.{0,20}wrong|rid.{0,30}(?:of type|type mismatch)"),
    ("uninitialized-rid", r"uninitialized.{0,30}rid|rid.{0,30}uninitialized"),
    ("rid-leak", r"rid.*leak|leak.*rid"),
    ("rid", r"\brid\b"),
    ("thread-access", r"caller thread|not allowed from.*thread|must be.*main thread"),
    ("cowdata", r"cowdata|cow data"),
    ("audio", r"audio|playback"),
    ("null-parameter", r"parameter.*null"),
    ("freed-instance", r"freed instance|previously freed"),
    ("resource-load", r"failed (?:loading|to load)|resource file not found"),
    ("parse", r"parse error"),
)
STACK_SITE = re.compile(r"(?:[/\(])([a-z][a-z0-9_]{0,64}\.(?:gd|cpp|c|hpp|h)):(\d{1,6})\)")
OPENING_RECEIPTS = ("walk", "chop", "mine", "carry", "payment", "camera", "counter", "conveyor", "raid")


def engine_diagnostics(output, prefix):
    fingerprints = Counter()
    lines = output.splitlines()
    reported = False
    for index, line in enumerate(lines):
        if line.startswith(prefix):
            reported = True
        if not ENGINE_ERROR.match(line):
            continue
        category = next((name for name, pattern in ERROR_CLASSES if re.search(pattern, line, re.I)), "engine")
        sites = []
        for stack in lines[index + 1:index + 9]:
            stack = stack.strip()
            if not stack or ENGINE_ERROR.match(stack) or stack.startswith(prefix):
                break
            if stack.startswith("at: ") or re.match(r"^\[\d+\] ", stack):
                site = STACK_SITE.search(stack)
                if site and len(sites) < 3:
                    sites.append(":".join(site.groups()))
        if category == "engine" and any("cowdata.h" in site for site in sites):
            category = "cowdata"
        fingerprints[(category, "after-sample" if reported else "before-sample", ",".join(sites))] += 1
    detail = " | ".join(f"{count}x {kind}/{phase}" + (" " + sites if sites else "")
                        for (kind, phase, sites), count in list(fingerprints.items())[:12])
    return sum(fingerprints.values()), detail


def engine_run(command, home, prefix, timeout):
    with subprocess.Popen(command, cwd=home, env=private_env(home, Path(command[0]).parent),
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                          errors="replace", start_new_session=True) as proc:
        try:
            output, _ = proc.communicate(timeout=timeout)
        except subprocess.TimeoutExpired:
            # xvfb-run owns both the X server and Godot. All must stop before deleting the profile.
            os.killpg(proc.pid, signal.SIGKILL)
            proc.communicate()
            raise ValueError(f"Godot exceeded the {timeout}-second deadline") from None
    errors, detail = engine_diagnostics(output, prefix)
    records = [line[len(prefix):] for line in output.splitlines() if line.startswith(prefix)]
    failed_receipts = ""
    if (proc.returncode != 0 or errors) and prefix == "PERF_SAMPLE " and len(records) == 1:
        try:
            sample = json.loads(records[0])
        except (ValueError, RecursionError):
            sample = None
        if isinstance(sample, dict) and isinstance(sample.get("route"), dict):
            route = sample["route"]
            keys = ("camera", "counter", "conveyor") if sample.get("scenario") == "paid-camp" else OPENING_RECEIPTS
            rejected = [key for key in keys if key not in route or route[key] is False]
            if rejected:
                failed_receipts = "; missing or false route checks: " + ", ".join(rejected)
    require(proc.returncode == 0 and not errors,
            f"Godot exit {proc.returncode}, {errors} engine errors" + (": " + detail if detail else "") + failed_receipts)
    require(len(records) == 1, f"expected exactly one {prefix.strip()} record")
    return json.loads(records[0])


def registered_levels(godot, project, script):
    with tempfile.TemporaryDirectory() as d:
        levels = engine_run([godot, "--headless", "--audio-driver", "Dummy", "--path", str(project),
                             "--script", script, "--", "--list-levels"], Path(d), "PERF_LEVELS ", 90)
    require(isinstance(levels, list) and levels and all(type(n) is int for n in levels)
            and levels == list(range(1, len(levels) + 1)), "invalid ordered World 1 registry")
    for level in levels:
        path = project / f"levels/data/w1_l{level:02}.json"
        require(path.is_file() and json.loads(path.read_text()).get("campaign_ordinal") == level,
                f"registered Level {level} has no matching definition")
        if level > 1:
            require(fixture_path(project, level).is_file(), f"missing Level {level} start fixture")
    return levels


def fixture_path(project, level):
    return project / f"tests/fixtures/w1_l{level:02}_start_v18.json"


def scenarios(level):
    return SCENARIOS if level == 1 else ("opening",)


def stage_fixture(project, level, profile, scenario="opening"):
    require(scenario in scenarios(level), f"scenario {scenario} unavailable for Level {level}")
    if scenario == "paid-camp":
        # Keep the original save envelope byte-for-byte. The game performs its v17 migration.
        encoded = (project / "tests/fixtures/camp_hud_paid.json").read_bytes()
        envelope = json.loads(encoded)
        payload = envelope.get("payload")
        require(isinstance(payload, str) and envelope.get("format") == 1
                and hashlib.sha256(payload.encode()).hexdigest() == envelope.get("sha256"),
                "corrupt paid-camp fixture envelope")
        snapshot = json.loads(payload)
        require(snapshot.get("version") == 17 and snapshot.get("settlement", {}).get("level") == 1,
                "expected Level 1 paid-camp v17 snapshot")
        (profile / "field-inventory-v1.json").write_bytes(encoded)
        return
    path = fixture_path(project, level)
    if level == 1 and not path.exists():
        return
    source = json.loads(path.read_text())
    if "payload" in source:
        payload = source["payload"]
        require(isinstance(payload, str) and source.get("format") == 1 and
                hashlib.sha256(payload.encode()).hexdigest() == source.get("sha256"),
                f"corrupt Level {level} fixture envelope")
        snapshot = json.loads(payload)
    else:
        snapshot = source
        payload = json.dumps(snapshot, separators=(",", ":"), ensure_ascii=False, allow_nan=False)
    require(isinstance(snapshot, dict) and snapshot.get("version") == 18 and
            isinstance(snapshot.get("settlement"), dict) and snapshot["settlement"].get("level") == level,
            f"wrong level or version in Level {level} fixture")
    envelope = {"format": 1, "payload": payload, "sha256": hashlib.sha256(payload.encode()).hexdigest()}
    (profile / "field-inventory-v1.json").write_text(json.dumps(envelope))


def host_key(renderer, godot_version):
    cpu = Path("/proc/cpuinfo")
    model = next((line.partition(":")[2].strip() for line in cpu.read_text().splitlines()
                  if line.startswith("model name")), "") if cpu.is_file() else platform.processor()
    # Equal CPU models on different workers are insufficient for a wall-time comparison.
    # The boot ID remains private and keeps paired checkouts comparable on this worker.
    boot = Path("/proc/sys/kernel/random/boot_id")
    require(boot.is_file(), "Linux worker boot identity is unavailable")
    quota = Path("/sys/fs/cgroup/cpu.max")
    identity = [platform.machine(), platform.release(), model, renderer, godot_version,
                boot.read_text().strip(), quota.read_text().strip() if quota.is_file() else "",
                "llvmpipe-four-threads"]
    return hashlib.sha256(json.dumps(identity).encode()).hexdigest()


def check_sample(row, level, preset, screen, scenario="opening"):
    require(isinstance(row, dict), "sample must be an object")
    require((row.get("ordinal"), row.get("preset"), row.get("width"), row.get("height"), row.get("seed"))
            == (level, preset, *SCREENS[screen], 113000 + level), "sample identity or viewport mismatch")
    require(isinstance(row.get("renderer"), str) and "llvmpipe" in row["renderer"].lower(),
            "sample did not use Mesa llvmpipe")
    require(scenario in scenarios(level) and row.get("scenario", "opening") == scenario,
            "sample scenario mismatch")
    route = row.get("route")
    if scenario == "paid-camp":
        require(isinstance(route, dict) and all(route.get(step) is True for step in
                ("counter", "conveyor", "camera")), "paid-camp active route receipt missing")
        evidence = row.get("evidence")
        require(row.get("rendered_frames") == 16 and isinstance(evidence, dict), "paid-camp frame count or evidence missing")
        keys = ("source_version", "loaded_version", "stock_before", "stock_after", "flight_progress", "moving_flight_draws", "customer_order",
                "customer_travel_m", "served_after", "served_before", "active_queue_draws", "camera_travel_m",
                "camera_zoom_before", "camera_zoom_after")
        require(all(number(evidence.get(k)) for k in keys), "invalid paid-camp measurement evidence")
        require(evidence["source_version"] == 17 and evidence["loaded_version"] == 18,
                "paid-camp source did not migrate from v17 to v18")
        require(evidence.get("lane") in ("meat", "wood", "stone")
                and evidence["stock_before"] - evidence["stock_after"] == 1
                and evidence["flight_progress"] > 0 and evidence["moving_flight_draws"] >= 2,
                "paid-camp did not render a debited moving conveyor load")
        require(evidence["customer_order"] > 0 and evidence["active_queue_draws"] > 0
                and evidence["customer_travel_m"] > .02 and evidence["served_after"] > evidence["served_before"],
                "paid-camp did not render an active customer")
        require(evidence["camera_travel_m"] > .02 and evidence["camera_zoom_before"] != evidence["camera_zoom_after"],
                "paid-camp camera did not pan and zoom")
    else:
        require(isinstance(route, dict) and all(route.get(step) is True for step in
                ("walk", "chop", "mine", "carry", "payment", "camera")), "mandatory route receipt missing")
        for step in ("counter", "conveyor", "raid"):
            observed = route.get(step)
            allowed = {"disabled in L1"} if step == "raid" and level == 1 else {"locked at this start"} if step != "raid" else set()
            require(observed is True or isinstance(observed, str) and observed in allowed, "invalid route receipt: " + step)
        require(type(row.get("rendered_frames")) is int and row["rendered_frames"] > 0, "no sampled render frames")
    metrics = row.get("metrics")
    require(isinstance(metrics, dict) and set(metrics) == set(METRICS)
            and all(number(v) for v in metrics.values()), "incomplete or invalid monitor sample")
    require(metrics["draw_calls"] > 0 and metrics["primitives"] > 0, "renderer reported zero geometry")
    times = [metrics[key] for key in WALL]
    require(times[0] > 0 and times == sorted(times), "invalid wall frame percentiles")


def measure(godot, xvfb, project, script, level, preset, screen, timeout, scenario="opening"):
    width, height = SCREENS[screen]
    with tempfile.TemporaryDirectory(dir="/tmp", prefix="havenline-l1-v3-") as d:
        profile = Path(d)
        home = profile / "home"
        home.mkdir()
        (profile / "L1-DISPOSABLE").write_text("HAVENLINE-ALFRED-V3-DISPOSABLE\n")
        stage_fixture(project, level, profile, scenario)
        args = [xvfb, "-a", "--server-args", f"-screen 0 {width}x{height}x24", godot,
                "--rendering-method", "gl_compatibility", "--windowed", "--resolution", f"{width}x{height}",
                "--audio-driver", "Dummy", "--fixed-fps", "60", "--path", str(project), "--script", script,
                "--", "--l1-disposable-profile=" + str(profile), f"--ordinal={level}", "--preset=" + preset,
                f"--seed={113000 + level}", "--scenario=" + scenario]
        row = engine_run(args, home, "PERF_SAMPLE ", timeout)
        check_sample(row, level, preset, screen, scenario)
        return row


def summarize(samples):
    result = {}
    for metric in METRICS:
        values = [row["metrics"][metric] for row in samples]
        result[metric] = {"min": min(values), "median": statistics.median(values), "max": max(values)}
    return result


def cell_key(level, preset, screen, scenario="opening"):
    # Preserve historical opening baseline keys, samples, and thresholds.
    name = f"W1-L{level:02}/{preset}/{screen}"
    return name if scenario == "opening" else name + "/" + scenario


def baseline(report, reviewed=None):
    """Derive a first set of ceilings from an entire measured matrix. Never overwrite a baseline."""
    expected = {cell_key(level, preset, screen, scenario) for level in report["registered_levels"]
                for preset, screen, scenario in itertools.product(PRESETS, SCREENS, scenarios(level))}
    if reviewed is None:
        budget = {"version": 1, "device_target": "Samsung Galaxy Z Fold7 / Snapdragon 8 Elite",
                  "scope": "CI software-GL counts and process times. Wall time is a same-host relative guard.",
                  "cells": {}}
    else:
        require(isinstance(reviewed, dict) and reviewed.get("version") == 1
                and isinstance(reviewed.get("cells"), dict), "malformed reviewed budget")
        budget = {**reviewed, "cells": dict(reviewed["cells"])}
    require(expected and budget["cells"].keys() <= expected and set(report["cells"]) == expected - budget["cells"].keys(),
            "baseline requires the complete matrix, with measurements only for missing cells")
    for key, cell in report["cells"].items():
        require(len(cell.get("samples", [])) >= 3 and not cell.get("error"),
                "baseline requires at least three successful repeats per cell")
        spread = cell["spread"]
        limits = {}
        for name in ABSOLUTE:
            peak = spread[name]["max"]
            if name.endswith("_ms"):
                limits[name] = math.ceil(peak * 1.5 * 1000) / 1000
            else:
                limits[name] = math.ceil(peak * 1.3)
        budget["cells"][key] = {
            "absolute_limits": limits, "wall_baseline_ms": {m: spread[m]["median"] for m in WALL},
            "host_key": cell["host_key"], "wall_factor": 1.5,
            "justification": "Observed peak +30% for counts/bytes and +50% for process times; same-host median wall +50%.",
        }
        if cell.get("mixed_workers"):
            budget["cells"][key]["wall_reference_mode"] = "paired-only"
    return budget


def compare(cell, budget, key, reference=None):
    require(isinstance(budget, dict) and budget.get("version") == 1 and
            isinstance(budget.get("device_target"), str) and bool(budget["device_target"])
            and isinstance(budget.get("cells"), dict), "malformed budget header")
    require(key in budget["cells"], "missing budget for " + key)
    entry = budget["cells"][key]
    require(isinstance(entry, dict), "malformed budget for " + key)
    limits = entry.get("absolute_limits")
    wall = entry.get("wall_baseline_ms")
    factor = entry.get("wall_factor")
    require(isinstance(limits, dict) and set(limits) == set(ABSOLUTE) and all(number(v) for v in limits.values())
            and isinstance(wall, dict) and set(wall) == set(WALL) and all(number(v) and v > 0 for v in wall.values())
            and number(factor) and factor > 1
            and ((isinstance(entry.get("host_key"), str) and re.fullmatch(r"[0-9a-f]{64}", entry["host_key"]))
                 or (entry.get("host_key") is None and entry.get("wall_reference_mode") == "paired-only"))
            and bool(entry.get("justification")), "malformed budget for " + key)
    calibrated = bool(cell["host_key"]) and entry["host_key"] == cell["host_key"]
    if reference is not None:
        other = reference.get("cells", {}).get(key)
        require(isinstance(other, dict) and not other.get("error") and bool(cell["host_key"])
                and other.get("host_key") == cell["host_key"],
                "missing or incompatible same-host wall reference for " + key)
        wall = {m: other["spread"][m]["median"] for m in WALL}
        calibrated = True
    rows = {}
    for name in METRICS:
        is_wall = name in WALL
        value = cell["spread"][name]["median" if is_wall else "max"]
        ceiling = wall[name] * factor if is_wall and calibrated else (None if is_wall else limits[name])
        if ceiling is None:
            state = "UNCALIBRATED"
        elif value > ceiling:
            state = "BREACH"
        elif value > 0.8 * ceiling:
            state = "WARN"
        else:
            state = "PASS"
        rows[name] = {"actual": value, "budget": ceiling, "margin": None if ceiling is None else ceiling - value,
                      "status": state}
    return rows


def display(value):
    return "—" if value is None else f"{value:,.3f}".rstrip("0").rstrip(".")


def write_report(report, output):
    output.mkdir(parents=True, exist_ok=True)
    report["timing_backend"] = "software GL"
    (output / "perf-report.json").write_text(json.dumps(report, indent=2, allow_nan=False) + "\n")
    lines = ["# Havenline software-GL profile", "",
             "Counts and process times come from Mesa llvmpipe. Wall time is relative to a matched "
             "host. These measurements do not establish Fold7 frame times.", ""]
    if report.get("error"):
        lines.extend([report["error"], ""])
    for key, cell in report["cells"].items():
        lines.extend(["## " + key, ""])
        if cell.get("error"):
            lines.extend(["Measurement failed: " + cell["error"], ""])
            continue
        lines.extend(["| Metric | Repeat min | Median | Max | Actual | Budget | Margin | Result |",
                      "|---|---:|---:|---:|---:|---:|---:|---|"])
        for name, spread in cell["spread"].items():
            result = cell.get("comparison", {}).get(name, {})
            actual = result.get("actual", spread["median" if name in WALL else "max"])
            fields = [spread["min"], spread["median"], spread["max"], actual,
                      result.get("budget"), result.get("margin")]
            label = name + " (software GL)" if name.endswith("_ms") else name
            lines.append("| " + " | ".join([label, *map(display, fields), result.get("status", "MEASURED")]) + " |")
        if cell.get("comparison_error"):
            lines.extend(["", cell["comparison_error"]])
        lines.append("")
    (output / "perf-report.md").write_text("\n".join(lines) + "\n")


def read_json(path):
    return json.loads(path.read_text())


def executable(name):
    path = shutil.which(name)
    require(path is not None, "command unavailable: " + name)
    return str(Path(path).resolve())


def replay(path):
    report = read_json(path)
    require(isinstance(report, dict) and not report.get("error") and report.get("version") == 1 and report.get("registered_levels")
            and isinstance(report.get("cells"), dict) and report["cells"], "malformed measurement report")
    for key, cell in report["cells"].items():
        require(isinstance(cell, dict) and not cell.get("error") and cell.get("samples"),
                "missing usable samples for " + key)
        scenario = cell.get("scenario", "opening")
        require(cell_key(cell["ordinal"], cell["preset"], cell["screen"], scenario) == key, "cell identity mismatch")
        require(cell["ordinal"] in report["registered_levels"] and cell["preset"] in PRESETS
                and cell["screen"] in SCREENS, "unregistered report cell")
        for row in cell["samples"]:
            check_sample(row, cell["ordinal"], cell["preset"], cell["screen"], scenario)
        if cell.get("mixed_workers"):
            receipts = cell.get("sample_sources")
            require(cell.get("host_key") is None and isinstance(receipts, list)
                    and len(receipts) == len(cell["samples"]) and len(set(receipts)) >= 2,
                    "mixed-worker baseline requires explicit sample sources")
        else:
            require(isinstance(cell.get("host_key"), str) and re.fullmatch(r"[0-9a-f]{64}", cell["host_key"]),
                    "missing measurement host identity")
        cell["spread"] = summarize(cell["samples"])
        cell.pop("comparison", None)
        cell.pop("comparison_error", None)
    return report


def run(args, report):
    if args.from_report:
        require(not (args.list_levels or args.list_cases), "--from-report is not a discovery source")
        for source in args.from_report:
            shard = replay(source)
            if not report["cells"]:
                report.update(shard)
            else:
                require(shard["registered_levels"] == report["registered_levels"]
                        and shard.get("engine") == report.get("engine"), "incompatible report shards")
                require(not (report["cells"].keys() & shard["cells"].keys()), "duplicate report cell")
                report["cells"].update(shard["cells"])
    else:
        require(args.repeats > 0 and args.timeout > 0, "repeats and timeout must be positive")
        project = args.project.resolve()
        script = args.script if args.script.startswith("res://") else str(Path(args.script).resolve())
        godot = executable(args.godot)
        levels = registered_levels(godot, project, script)
        if args.list_levels or args.list_cases:
            cases = [{"ordinal": n, "scenario": s} for n in levels for s in scenarios(n)]
            print(json.dumps(cases if args.list_cases else levels))
            return 0
        report["registered_levels"] = levels
        ordinals = [args.ordinal] if args.ordinal is not None else levels
        require(all(n in levels for n in ordinals), "requested level is not registered")
        xvfb = executable("xvfb-run")
        with tempfile.TemporaryDirectory() as directory:
            engine = subprocess.check_output([godot, "--version"], env=private_env(Path(directory)),
                                             text=True, timeout=30).strip()
        require(engine.startswith("4.7.2.stable"), "Godot 4.7.2 stable is required")
        report["engine"] = engine
        cases = [(n, s) for n in ordinals for s in scenarios(n) if not args.scenario or args.scenario == s]
        require(cases, "requested scenario is unavailable for the requested level")
        for (level, scenario), preset, screen in itertools.product(
            cases, [args.preset] if args.preset else PRESETS, [args.screen] if args.screen else SCREENS
        ):
            key = cell_key(level, preset, screen, scenario)
            cell = {"ordinal": level, "preset": preset, "screen": screen, "scenario": scenario, "samples": []}
            report["cells"][key] = cell
            try:
                for index in range(args.repeats):
                    print(f"{key} repeat {index + 1}/{args.repeats}", flush=True)
                    result = measure(godot, xvfb, project, script, level, preset, screen, args.timeout, scenario)
                    cell["host_key"] = host_key(result["renderer"], engine)
                    cell["samples"].append(result)
                    cell["spread"] = summarize(cell["samples"])
            except (OSError, ValueError) as exc:
                cell["error"] = str(exc)
            write_report(report, args.output)
    if args.extend_budget:
        require(args.write_budget, "--extend-budget requires --write-budget")
    if args.write_budget:
        require(args.measure, "--write-budget requires --measure")
        generated = baseline(report, read_json(args.extend_budget) if args.extend_budget else None)
        if args.calibration_sha:
            require(re.fullmatch(r"[0-9a-f]{40}", args.calibration_sha), "invalid calibration commit SHA")
            generated["calibration_sha"] = args.calibration_sha
        with args.write_budget.open("x") as out:
            json.dump(generated, out, indent=2, allow_nan=False)
            out.write("\n")
    budget = None if args.measure else read_json(args.budget)
    reference = replay(args.wall_reference) if args.wall_reference else None
    failed = False
    print("Level/preset/screen           draw calls      primitives    result")
    for key, cell in report["cells"].items():
        if cell.get("error"):
            print(f"{key:30} FAILED: {cell['error']}")
            failed = True
            continue
        state = "MEASURED"
        if not args.measure:
            try:
                comparison = compare(cell, budget, key, reference)
                cell["comparison"] = comparison
                states = {row["status"] for row in comparison.values()}
                state = next(s for s in ("BREACH", "WARN", "UNCALIBRATED", "PASS") if s in states)
                failed |= "BREACH" in states
            except (ValueError, KeyError, TypeError) as exc:
                cell["comparison_error"] = str(exc)
                state = "INVALID: " + str(exc)
                failed = True
        print(f"{key:30} {cell['spread']['draw_calls']['max']:10,.0f} "
              f"{cell['spread']['primitives']['max']:16,.0f}   {state}")
    return int(failed)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=PROJECT)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--script", default=SCRIPT)
    parser.add_argument("--list-levels", action="store_true")
    parser.add_argument("--list-cases", action="store_true", help="print registered ordinal/scenario matrix")
    parser.add_argument("--scenario", choices=SCENARIOS)
    parser.add_argument("--ordinal", type=int)
    parser.add_argument("--preset", choices=PRESETS)
    parser.add_argument("--screen", choices=SCREENS)
    parser.add_argument("--output", type=Path, default=Path("perf-results"))
    parser.add_argument("--repeats", type=int, default=3)
    parser.add_argument("--timeout", type=int, default=720, help="seconds per fresh process")
    parser.add_argument("--budget", type=Path, default=HERE / "perf_budget.json")
    parser.add_argument("--measure", action="store_true", help="measure without budget comparison")
    parser.add_argument("--from-report", type=Path, action="append",
                        help="revalidate a measured report without rerendering; repeat for disjoint shards")
    parser.add_argument("--wall-reference", type=Path, help="paired same-host base-commit measurement report")
    parser.add_argument("--write-budget", type=Path, help="write the first complete baseline to a new file")
    parser.add_argument("--extend-budget", type=Path, help="preserve reviewed cells and calibrate only missing cells")
    parser.add_argument("--calibration-sha", help="exact source commit for the measurements added to the budget")
    args = parser.parse_args()
    report = {"version": 1, "registered_levels": [], "cells": {}}
    try:
        code = run(args, report)
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        report["error"] = str(exc)
        print("Profile error: " + str(exc), file=sys.stderr)
        code = 1
    if not (args.list_levels or args.list_cases):
        write_report(report, args.output)
    return code


if __name__ == "__main__":
    raise SystemExit(main())

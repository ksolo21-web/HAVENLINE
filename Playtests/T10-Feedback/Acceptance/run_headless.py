#!/usr/bin/env python3
"""Run the 0.10.7 playground acceptance tests against overlaid sources.

Copies HavenlineLevel1 into a disposable directory, then overlays scripts in the
same order the 0.10.7 APK was built: T10-Feedback/Source, Checkpoint-Update,
Crude-Oil-and-Blades/Source. Does not modify the worktree game code.

Usage:
  python3 Playtests/T10-Feedback/Acceptance/run_headless.py
  python3 Playtests/T10-Feedback/Acceptance/run_headless.py --only issue01_frametime
"""
from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
ACCEPTANCE = Path(__file__).resolve().parent
GODOT = Path("/home/box/opt/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64")
LAYERS = [
    ROOT / "Playtests/T10-Feedback/Source",
    ROOT / "Playtests/T10-Feedback/Checkpoint-Update",
    ROOT / "Playtests/T10-Feedback/Crude-Oil-and-Blades/Source",
]
SUITES = [
    ("source_contracts", "qa_0107_source_contracts.gd", 90),
    ("issue01_frametime", "qa_0107_issue01_frametime.gd", 300),
    ("issue03_deposit_sides", "qa_0107_issue03_deposit_sides.gd", 300),
    ("issue05_truck_redock", "qa_0107_issue05_truck_redock.gd", 420),
    ("issue05_fence_escape", "qa_0107_issue05_fence_escape.gd", 300),
    ("issue04_rock_break", "qa_0107_issue04_rock_break.gd", 240),
    ("issue07_survivor_first_frame", "qa_0107_issue07_survivor_first_frame.gd", 240),
    ("issue07_machine_spawn", "qa_0107_issue07_machine_spawn.gd", 300),
]


def overlay(dest: Path) -> list[str]:
    copied: list[str] = []
    src = ROOT / "HavenlineLevel1"
    shutil.copytree(src, dest, symlinks=True, dirs_exist_ok=True, ignore=shutil.ignore_patterns(".godot"))
    for layer in LAYERS:
        for path in layer.glob("*.gd"):
            shutil.copy2(path, dest / path.name)
            copied.append(f"{layer.name}/{path.name}")
    tests = dest / "tests"
    tests.mkdir(exist_ok=True)
    for path in ACCEPTANCE.glob("qa_0107_*.gd"):
        shutil.copy2(path, tests / path.name)
        copied.append(f"Acceptance/{path.name}")
    return copied


def make_profile(tag: str) -> Path:
    name = f"havenline-l1-v3-w0107-{tag}"
    path = Path("/tmp") / name
    if path.exists():
        shutil.rmtree(path)
    path.mkdir()
    (path / "L1-DISPOSABLE").write_text("HAVENLINE-ALFRED-V3-DISPOSABLE\n")
    return path


def run_suite(project: Path, suite: str, script: str, timeout: int, log_dir: Path) -> dict:
    profile = make_profile(suite.replace("_", "")[:24])
    log_path = log_dir / f"{suite}.log"
    cmd = [
        str(GODOT),
        "--headless",
        "--fixed-fps",
        "60",
        "--audio-driver",
        "Dummy",
        "--path",
        str(project),
        "--script",
        f"res://tests/{script}",
        "--",
        f"--l1-disposable-profile={profile}",
    ]
    # --fixed-fps 60 matches the existing playground tests and keeps await physics_frame from hanging
    # in headless. Frame-time assertions still measure field._physics_process work in microseconds.
    if os.environ.get("T10_OVERLAY"):
        env_overlay = os.environ["T10_OVERLAY"]
    else:
        env_overlay = ""
    env = os.environ.copy()
    env.setdefault("XDG_CONFIG_HOME", str(project / ".xdg-config"))
    env.setdefault("XDG_DATA_HOME", str(project / ".xdg-data"))
    start = time.time()
    try:
        proc = subprocess.run(
            cmd,
            cwd=str(project),
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            timeout=timeout,
            check=False,
        )
        output = proc.stdout.decode("utf-8", "replace")
        code = proc.returncode
        timed_out = False
    except subprocess.TimeoutExpired as exc:
        output = (exc.stdout or b"").decode("utf-8", "replace") + f"\nTIMEOUT after {timeout}s\n"
        code = 124
        timed_out = True
    elapsed = time.time() - start
    log_path.write_text(output)
    passed = code == 0 and not timed_out and "QA_0107 " in output
    # Godot can exit 0 only if Harness.finish ran; treat missing banner as a failure.
    if code == 0 and "QA_0107 " not in output:
        passed = False
        code = 2
    # A SCRIPT ERROR that aborts a probe must never count as a pass, even if finish() exited 0.
    if "SCRIPT ERROR" in output:
        passed = False
        if code == 0:
            code = 1
    return {
        "suite": suite,
        "script": script,
        "exit": code,
        "timed_out": timed_out,
        "passed": passed,
        "seconds": round(elapsed, 2),
        "log": str(log_path),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--only", action="append", default=[])
    parser.add_argument("--log-dir", type=Path, default=ACCEPTANCE / "run-logs")
    args = parser.parse_args()
    if not GODOT.is_file():
        print("Godot 4.7.2 binary missing:", GODOT, file=sys.stderr)
        return 3
    args.log_dir.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="havenline-qa0107-", dir="/tmp"))
    print("overlay project", work)
    copied = overlay(work)
    print("overlaid", len(copied), "files")
    results = []
    status = 0
    try:
        for suite, script, timeout in SUITES:
            if args.only and suite not in args.only and not any(suite.startswith(x) or x in suite for x in args.only):
                continue
            print("==>", suite)
            row = run_suite(work, suite, script, timeout, args.log_dir)
            results.append(row)
            print("   exit", row["exit"], "passed", row["passed"], "seconds", row["seconds"])
            if not row["passed"]:
                status = 1
    finally:
        shutil.rmtree(work, ignore_errors=True)
    print("QA_0107_SUMMARY", results)
    return status


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Run the W1 Lane D desktop storage restart regression in disposable profiles."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

MARK = "HAVENLINE-ALFRED-V3-DISPOSABLE\n"
SAVE = "field-inventory-v1.json"
ZERO = {"wood": 0, "stone": 0, "meat": 0}
CHECK_COUNTS = {"seed": 2, "pause": 6, "kill": 5, "reopen_pause": 4, "reopen_kill": 4, "verify_pause": 8, "verify_kill": 8}


def run(godot, project, script, profile, phase, logs, expected=None):
    name = logs / (phase + ".log")
    command = [godot, "--headless", "--fixed-fps", "60", "--audio-driver", "Dummy",
               "--path", str(project), "--script", str(script), "--",
               "--l1-disposable-profile=" + str(profile)]
    env = dict(os.environ, XDG_DATA_HOME=str(profile / "data"),
               XDG_CONFIG_HOME=str(profile / "config"), XDG_CACHE_HOME=str(profile / "cache"),
               BULK_PHASE=phase, BULK_EXPECT_STORED=json.dumps(expected))
    cut = phase in {"pause", "kill"}
    with name.open("w") as stream, subprocess.Popen(command, stdout=stream, stderr=stream, env=env) as child:
        try:
            if cut:
                deadline = time.monotonic() + 60
                while time.monotonic() < deadline and child.poll() is None:
                    if "BULK CUT READY" in name.read_text(errors="replace").splitlines():
                        child.kill()
                        break
                    time.sleep(0.1)
            code = child.wait(timeout=70 if not cut else 5)
        finally:
            if child.poll() is None:
                child.kill()
                child.wait()
    lines = name.read_text(errors="replace").splitlines()
    prefix = "BULK VERDICT "
    verdicts = [json.loads(line[len(prefix):]) for line in lines if line.startswith(prefix)]
    if (code != (-9 if cut else 0)
            or (cut and "BULK CUT READY" not in lines)
            or len(verdicts) != 1 or len(verdicts[0]) != CHECK_COUNTS[phase]
            or any(value is not True for value in verdicts[0].values())
            or any(line.lstrip().startswith(("ERROR:", "SCRIPT ERROR:", "FATAL:")) for line in lines)):
        raise RuntimeError(f"{phase} failed (status {code}); see {name}")
    print(f"{phase}: {CHECK_COUNTS[phase]}/{CHECK_COUNTS[phase]}")
    return lines


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path, help="Imported HavenlineLevel1 project")
    parser.add_argument("logs", type=Path, help="New directory for seven phase logs")
    parser.add_argument("--godot", default="godot")
    args = parser.parse_args()
    project = args.project.resolve(strict=True)
    script = project / "tests/w1/d/test_storage_interruption.gd"
    if not (project / "project.godot").is_file() or not script.is_file():
        parser.error("import the project and add the fixture before running")
    logs = args.logs.resolve()
    logs.mkdir(parents=True, exist_ok=False)
    with (tempfile.TemporaryDirectory(prefix="havenline-l1-v3-bulk-seed-", dir="/tmp") as seed,
          tempfile.TemporaryDirectory(prefix="havenline-l1-v3-bulk-pause-", dir="/tmp") as pause,
          tempfile.TemporaryDirectory(prefix="havenline-l1-v3-bulk-kill-", dir="/tmp") as killed):
        profiles = {k: Path(v) for k, v in (("seed", seed), ("pause", pause), ("kill", killed))}
        for profile in profiles.values():
            (profile / "L1-DISPOSABLE").write_text(MARK)
        run(args.godot, project, script, profiles["seed"], "seed", logs)
        for phase in ("pause", "kill"):
            profile = profiles[phase]
            shutil.copyfile(profiles["seed"] / SAVE, profile / SAVE)
            rows = run(args.godot, project, script, profile, phase, logs)
            expected = ZERO
            if phase == "pause":
                row = next(line for line in rows if line.startswith("BULK PAUSED "))
                expected = json.loads(row.removeprefix("BULK PAUSED "))["stored"]
            run(args.godot, project, script, profile, "reopen_" + phase, logs, expected)
            run(args.godot, project, script, profile, "verify_" + phase, logs)
    print("PASS: 37/37 desktop storage interruption checks")


if __name__ == "__main__":
    main()

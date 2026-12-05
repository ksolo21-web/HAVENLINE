"""Cold GL streaming checks and optional 500-seed gate soak."""
import argparse
import json
from pathlib import Path
import shutil
import tempfile

from run_level1_suites import PROJECT, Scenario, SCENARIOS, classify, isolated_environment, run_phase, run_suite


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("check", choices=("stream", "gate-soak"))
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    godot = shutil.which("godot")
    if args.check == "gate-soak":
        suite = "tests/qa_gate_corner_controls.gd"
        SCENARIOS[suite] = [Scenario((f"--seed={seed}",)) for seed in range(1, 501)]
        result = run_suite(PROJECT, suite, godot, args.out, {})
        print(result)
        return result.unexpected
    for index in range(1, 21):
        log = args.out / f"stream-{index:02}.log"
        with tempfile.TemporaryDirectory() as directory, log.open("wb") as output:
            env = isolated_environment(Path(directory))
            env["LIBGL_ALWAYS_SOFTWARE"] = "1"
            command = [shutil.which("xvfb-run"), "-a", godot, "--rendering-method", "gl_compatibility",
                       "--resolution", "320x240", "--audio-driver", "Dummy", "--path", str(PROJECT),
                       "--script", "res://tests/stream_tracks_tower.gd"]
            code = run_phase(command, PROJECT, env, output, 90, False)
        status, detail = classify(log, code, code is None, 90)
        contents = log.read_text(errors="replace")
        receipts = [json.loads(line.removeprefix("STREAM_TRACKS_TOWER ")) for line in contents.splitlines()
                    if line.startswith("STREAM_TRACKS_TOWER ")]
        if status != "PASS" or len(receipts) != 1 or receipts[0].get("pass") is not True or "leak" in contents.lower():
            raise RuntimeError(f"Cold GL load {index} failed: {detail}; see {log}")
        print(f"Cold GL load {index}/20 passed on {receipts[0]['renderer']}", flush=True)
    return False


if __name__ == "__main__":
    raise SystemExit(main())

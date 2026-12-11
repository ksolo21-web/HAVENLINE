#!/usr/bin/env python3
"""Measure the same canopy encounter with combat apertures on and off."""
import argparse
import json
import shutil
import tempfile
from pathlib import Path

from run_level_profiles import HERE, PROJECT, engine_run, require, stage_fixture

PANELS = ("fold7_cover", "fold7_inner", "flip7_inner", "flip7_cover")
SCRIPT = "res://tests/perf_canopy_fight.gd"


def measure(godot, xvfb, level, size, on_first):
    width, height = size
    with tempfile.TemporaryDirectory(prefix="havenline-l1-v3-canopy-") as folder:
        profile = Path(folder)
        (profile / "L1-DISPOSABLE").write_text("HAVENLINE-ALFRED-V3-DISPOSABLE\n")
        stage_fixture(PROJECT, level, profile, "paid-camp" if level == 1 else "opening")
        command = [
            xvfb, "-a", "--server-args", f"-screen 0 {width}x{height}x24",
            godot, "--rendering-method", "gl_compatibility", "--windowed",
            "--resolution", f"{width}x{height}", "--audio-driver", "Dummy",
            "--fixed-fps", "60", "--path", str(PROJECT), "--script", SCRIPT,
            "--", f"--l1-disposable-profile={profile}",
        ]
        if on_first:
            command.append("--on-first")
        result = engine_run(command, profile, "CANOPY_PAIR ", 480)
        require((result["level"], result["width"], result["height"]) == (level, width, height),
                "Canopy profile used a different level or viewport")
        require("llvmpipe" in result["renderer"].lower(), "Canopy profile did not use Mesa llvmpipe")
        return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--panel", nargs="+", choices=PANELS, default=PANELS)
    parser.add_argument("--level", nargs="+", type=int, choices=(1, 10), default=(1, 10))
    args = parser.parse_args()
    godot, xvfb = (shutil.which(exe) for exe in ("godot", "xvfb-run"))
    require(godot and xvfb, "Godot and xvfb-run must be installed")
    screens = json.loads((HERE.parent / "four_screen_layout" / "screens.json").read_text())
    args.output.parent.mkdir(parents=True, exist_ok=True)
    results = {}
    for level in args.level:
        for index, panel in enumerate(args.panel):
            label = f"L{level:02}/{panel}"
            print(label, flush=True)
            results[label] = measure(godot, xvfb, level, screens[panel]["size"], index % 2 == int(level == 10))
            args.output.write_text(json.dumps(results, indent=2) + "\n")


if __name__ == "__main__":
    main()

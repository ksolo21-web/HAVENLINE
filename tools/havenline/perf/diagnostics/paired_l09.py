"""Five counterbalanced rounds on one worker, separate from all budget decisions."""
import csv
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from run_level_profiles import executable, measure

base, head, out = map(Path, sys.argv[1:])
out.mkdir(parents=True, exist_ok=True)
probe = str(head.resolve() / "tests/perf_profile_level.gd")
with (out / "samples.csv").open("w", newline="") as stream:
    rows = csv.writer(stream)
    rows.writerow(["round", "side", "sample", "seed", "peak_physics_ms", "max_steps",
                   "steps_by_frame", "waits_over_1ms_by_frame"])
    for n in range(1, 6):
        sides = [("base", base), ("head", head)]
        for side, project in sides if n % 2 else reversed(sides):
            for i in range(1, 4):
                sample = measure(executable("godot"), executable("xvfb-run"), project.resolve(),
                                 probe, 9, "Ultra", "inner", 600)
                frames = sample["frame_trace"]
                assert len(frames) == 60
                steps = [f["physics_steps"] for f in frames]
                waits = [(f["frame"], w) for f in frames for w in f["sync_waits"]]
                (out / f"round-{n}-{side}-{i}.json").write_text(json.dumps(sample))
                rows.writerow([n, side, i, sample["seed"], sample["metrics"]["physics_process_ms"],
                               max(steps), json.dumps(steps), json.dumps(waits)])
                stream.flush()

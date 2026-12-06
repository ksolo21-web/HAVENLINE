"""Measure true native renders with one optimization subtracted at a time."""
import argparse
import json
from statistics import median
import tempfile
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from run_level_profiles import engine_run, executable, stage_fixture


def replace_once(source, old, new):
    if source.count(old) != 1:
        raise ValueError("Diagnostic observer no longer matches its source")
    return source.replace(old, new)


def instrument(src, dst, mode):
    # Imported resources are large and read-only. Only these disposable copies
    # of the application scripts receive observers or comparison controls.
    for path in src.iterdir():
        if path.name not in ("tests", "field_environment.gd", "field_hud.gd"):
            (dst / path.name).symlink_to(path)
    tests = dst / "tests"
    tests.mkdir()
    for path in (src / "tests").iterdir():
        (tests / path.name).symlink_to(path)
    shutil.copyfile(HERE / "cold_trace.gd", tests / "cold_trace.gd")
    trace = 'preload("res://tests/cold_trace.gd")'
    env = (src / "field_environment.gd").read_text()
    old = "if depth_enabled and paint is BaseMaterial3D: paint = _grove_paint(paint)"
    # Keep depth topology the same on the pine control. Only the lit swap is
    # removed; all source placements and visible materials come from the field.
    body = 'var before := TRACE.snapshot()\n\t\t\t\t\tpaint = _grove_paint(paint)\n\t\t\t\t\tTRACE.record("pine_swap", before)'
    if mode == "no-pine":
        body = 'paint.set_meta(&"cold_depth_reuse", true)'
        depth = dst / "field_pine_depth.gd"
        source = depth.read_text()
        depth.unlink()
        depth.write_text(replace_once(source, 'material.has_meta(&"grove_source")',
                                  '(material.has_meta(&"grove_source") or material.has_meta(&"cold_depth_reuse"))'))
    env = replace_once(env, old, 'if depth_enabled and paint is BaseMaterial3D:\n\t\t\t\t\t' + body.replace("TRACE", trace))
    (dst / "field_environment.gd").write_text(env)
    hud = (src / "field_hud.gd").read_text()
    if mode == "no-glyph":
        hud = replace_once(hud, "glyph_canvas_scale = scale_now", "glyph_canvas_scale = scale_now\n\treturn")
    else:
        hud = replace_once(hud, "var item := RenderingServer.canvas_item_create()", "var before := TRACE.snapshot()\n\tvar item := RenderingServer.canvas_item_create()".replace("TRACE", trace))
        observer = 'TRACE.record("glyph_prime", before)'
        if mode == "verify":
            observer += '\n\tTRACE.challenge(item, scale_now)'
        hud = replace_once(hud, "RenderingServer.free_rid(item)", (observer + '\n\tRenderingServer.free_rid(item)').replace("TRACE", trace))
    (dst / "field_hud.gd").write_text(hud)


def run(project, out, modes, rounds, driver=None):
    out.mkdir(parents=True, exist_ok=True)
    for n in range(rounds):
        for mode in modes[n % len(modes):] + modes[:n % len(modes)]:
            with tempfile.TemporaryDirectory(prefix="havenline-l1-v3-cold-") as tmp:
                root = Path(tmp)
                src = root / "project"
                src.mkdir()
                instrument(project, src, mode)
                (root / "L1-DISPOSABLE").write_text("HAVENLINE-ALFRED-V3-DISPOSABLE\n")
                home = root / "home"
                home.mkdir()
                stage_fixture(src, 9, root, "opening")
                args = [executable("xvfb-run"), "-a", "--server-args=-screen 0 2000x2600x24",
                        executable("godot"), "--path", str(src), "--rendering-method", "gl_compatibility",
                        "--windowed", "--resolution", "1968x2184", "--fixed-fps", "60",
                        "--audio-driver", "Dummy", "--script", str(HERE / "cold_probe.gd"),
                        "--", "--l1-disposable-profile=" + str(root)]
                if driver:
                    counters = home / "driver-counters"
                    counters.write_bytes(bytes(48))
                    args[3:3] = [executable("env"), f"LD_AUDIT={driver}", f"COLD_GL_COUNTERS={counters}"]
                receipt = engine_run(args, home, "COLD_PROBE ", 420)
                if driver:
                    start, _, end = receipt["driver_snapshots"]
                    assert start and all(end[k]["calls"] > start[k]["calls"] for k in start), (start, end)
                (out / f"{mode}-{n+1}.json").write_text(json.dumps(receipt))
                events = receipt["events"]
                if mode == "verify":
                    challenges = [e for e in events if e["site"] == "glyph_challenge"]
                    assert [e["phase"] for e in challenges] == ["boot", "fold", "unfold"], challenges
                    assert all(e["already_cached"] for e in challenges)
                primes = [e["phase"] for e in events if e["site"] == "glyph_prime"]
                assert primes == ([] if mode == "no-glyph" else ["boot", "fold", "unfold"]), primes
                assert not any(e["phase"] == "first_gameplay" for e in events)
                swaps = [e for e in events if e["site"] == "pine_swap"]
                assert (len(swaps) > 0) == (mode != "no-pine")
                assert all(e["phase"] == "boot" for e in swaps)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("project", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--rounds", type=int, default=3)
    p.add_argument("--modes", nargs="+", default=["both", "no-glyph", "no-pine"])
    p.add_argument("--driver-profile", action="store_true",
                   help="Separate attribution run outside the timing medians")
    args = p.parse_args()
    if args.driver_profile:
        with tempfile.TemporaryDirectory() as temp:
            driver = Path(temp) / "cold-gl.so"
            subprocess.run(["cc", "-O2", "-shared", "-fPIC", str(HERE / "cold_gl.c"), "-o", str(driver)], check=True)
            run(args.project.resolve(), args.out, args.modes, args.rounds, driver)
        sys.exit(0)
    run(args.project.resolve(), args.out, args.modes, args.rounds)
    if set(args.modes) == {"no-glyph", "no-pine", "both"}:
        run(args.project.resolve(), args.out, ["verify"], 1)
        summary = {}
        for mode in args.modes:
            metrics = {}
            for n in range(1, args.rounds + 1):
                r = json.loads((args.out / f"{mode}-{n}.json").read_text())
                values = {"setup_ms": r["setup_ms"], "first_draw_ms": r["first_draw"]["ms"],
                          "remaining_11_draw_ms": r["remaining_11_draw_ms"], "boot_ms": r["boot_12_draw_ms"],
                          "first_gameplay_ms": r["first_gameplay"]["ms"],
                          "first_gameplay_static_bytes": r["first_gameplay"]["static_bytes"],
                          "first_gameplay_video_bytes": r["first_gameplay"]["video_bytes"]}
                for i, phase in enumerate(("fold", "unfold")):
                    values[phase + "_three_draw_ms"] = r["flips"][i]["three_draw_ms"]
                    values[phase + "_static_bytes"] = r["flips"][i]["static_bytes"]
                    values[phase + "_video_bytes"] = r["flips"][i]["video_bytes"]
                for site in ("pine_swap", "glyph_prime"):
                    for phase in ("boot", "fold", "unfold", "first_gameplay"):
                        spans = [e for e in r["events"] if e["site"] == site and e["phase"] == phase]
                        for unit in ("us", "static_bytes", "video_bytes"):
                            values[f"{site}_{phase}_{unit}"] = sum(e[unit] for e in spans)
                for key, value in values.items():
                    metrics.setdefault(key, []).append(value)
            summary[mode] = {key: median(values) for key, values in metrics.items()}
        for component in ("pine", "glyph"):
            summary[component + "_added"] = {key: value - summary["no-" + component][key]
                                             for key, value in summary["both"].items()}
        (args.out / "summary.json").write_text(json.dumps(summary, indent=2))

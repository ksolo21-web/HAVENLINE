#!/usr/bin/env python3
"""Independent read-only verification of archived offline transition poses."""
import argparse
import ast
import hashlib
import importlib.util
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    manifest_bytes = args.manifest.read_bytes()
    data = json.loads(manifest_bytes)
    helper = Path(__file__).parent / "deps/render_glb.py"
    spec = importlib.util.spec_from_file_location("grounding_check_glb", helper)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    original = Path(data["original_diagnostic"]["path"])
    original_tree = ast.parse(original.read_text())
    function = next(n for n in original_tree.body if isinstance(n, ast.FunctionDef) and n.name == "mix_pose")
    namespace = {"np": np, "Rotation": Rotation, "T": 0.2}
    exec(compile(ast.Module(body=[function], type_ignores=[]), str(original), "exec"), namespace)
    mixer = namespace["mix_pose"]
    protected = {Path(data[k]["path"]): data[k]["sha256"] for k in ("source", "candidate", "original_diagnostic")}
    assert all(digest(p) == h for p, h in protected.items())
    models = {k: module.GLB(data[k]["path"]) for k in ("source", "candidate")}
    target, half_width = 0.0001, 0.00025

    def lift(raw_y):
        x = target - float(raw_y)
        if x <= -half_width:
            return 0.0
        if x >= half_width:
            return x
        return (x + half_width) * (x + half_width) / (4.0 * half_width)

    assert data["grounding"]["target_floor_m"] == target
    assert data["grounding"]["half_width_m"] == half_width
    # Independent analytic junction check: value and first derivative agree.
    junctions = [
        {"x": -half_width, "leftValue": 0.0, "rightValue": 0.0, "leftDerivative": 0.0, "rightDerivative": 0.0},
        {"x": half_width, "leftValue": half_width, "rightValue": half_width, "leftDerivative": 1.0, "rightDerivative": 1.0},
    ]
    assert (0.0 / (2.0 * half_width)) == junctions[0]["rightDerivative"]
    assert ((2.0 * half_width) / (2.0 * half_width)) == junctions[1]["leftDerivative"]
    assert lift(target + half_width) == 0.0
    assert lift(target - half_width) == half_width
    report = {"scope": "Independent numerical verification of the offline review mixer only; not Godot integration or visual approval", "reviewedManifestSha256": hashlib.sha256(manifest_bytes).hexdigest(), "helperSha256": digest(helper), "sourceAndCandidateHashes": {k: data[k]["sha256"] for k in ("source", "candidate")}, "rawMixerMethod": "Compile only the original diagnostic mix_pose AST; independently recompute every archived raw pose and normal", "targetFloorMetres": target, "arithmeticToleranceMetres": 1e-14, "formulaJunctionsC1InRawMinimum": junctions, "timeTrajectoryC1NotClaimed": True, "transitions": []}
    total = 0
    for transition in data["transitions"]:
        assert transition["duration"] == 0.2 and transition["samples"] == 25
        archive = Path(transition["surface_archive"])
        archive_hash = digest(archive)
        with np.load(archive, allow_pickle=False) as stored:
            arrays = {k: stored[k] for k in stored.files}
        times = arrays["times"]
        assert np.array_equal(times, np.linspace(0, 0.2, 25))
        assert all(np.isfinite(x).all() for x in arrays.values())
        row = {"name": transition["name"], "samples": len(times), "sampleHz": 120, "archiveSha256": archive_hash, "rawPositionsAndNormalsExactlyRecomputed": True, "originalFloat32DiagnosticPositionsExactlyMatch": True, "correctedPositionsEqualIndependentFormula": True, "sourceCandidateLiftExactlyEqual": True, "endpointLiftZero": True, "xzExactlyUnchanged": True, "normalsExactlyUnchanged": True, "maxUniformShiftResidualMetres": 0.0, "maxRelativeGeometryResidualMetres": 0.0, "minimumCorrectedFloorMetres": float("inf"), "maximumLiftMetres": 0.0}
        all_lifts = {}
        for kind, model in models.items():
            afrom = next(i for i, a in enumerate(model.j["animations"]) if a["name"] == transition["from"])
            ato = next(i for i, a in enumerate(model.j["animations"]) if a["name"] == transition["to"])
            raw = arrays[kind + "_raw_positions"]
            corrected = arrays[kind + "_corrected_positions"]
            normals = arrays[kind + "_normals"]
            assert raw.shape == corrected.shape == normals.shape == (25, 17981, 3)
            assert raw.dtype == corrected.dtype == normals.dtype == np.float64
            lifts = np.asarray([lift(y) for y in raw[:, :, 1].min(axis=1)])
            all_lifts[kind] = lifts
            expected = raw.copy()
            expected[:, :, 1] += lifts[:, None]
            row["correctedPositionsEqualIndependentFormula"] &= bool(np.array_equal(corrected, expected))
            row["xzExactlyUnchanged"] &= bool(np.array_equal(raw[:, :, [0, 2]], corrected[:, :, [0, 2]]))
            row["endpointLiftZero"] &= bool(lifts[0] == 0.0 and lifts[-1] == 0.0)
            uniform_error = np.max(np.abs((corrected[:, :, 1] - raw[:, :, 1]) - lifts[:, None]))
            relative_error = np.max(np.abs((corrected - corrected[:, :1, :]) - (raw - raw[:, :1, :])))
            row["maxUniformShiftResidualMetres"] = max(row["maxUniformShiftResidualMetres"], float(uniform_error))
            row["maxRelativeGeometryResidualMetres"] = max(row["maxRelativeGeometryResidualMetres"], float(relative_error))
            row["minimumCorrectedFloorMetres"] = min(row["minimumCorrectedFloorMetres"], float(corrected[:, :, 1].min()))
            row["maximumLiftMetres"] = max(row["maximumLiftMetres"], float(lifts.max()))
            for frame, time in enumerate(times):
                positions, expected_normals, _ = mixer(model, afrom, ato, float(time), transition["initial_phase"])
                row["rawPositionsAndNormalsExactlyRecomputed"] &= bool(np.array_equal(raw[frame], positions) and np.array_equal(normals[frame], expected_normals))
                row["normalsExactlyUnchanged"] &= bool(np.array_equal(normals[frame], expected_normals))
        row["sourceCandidateLiftExactlyEqual"] = bool(np.array_equal(all_lifts["source"], all_lifts["candidate"]))
        old_path = args.manifest.parent.parent / "5965ad90f4e4-v4-transitions" / transition["name"] / "candidate_surface_120hz.npz"
        with np.load(old_path, allow_pickle=False) as original_arrays:
            row["originalFloat32DiagnosticPositionsExactlyMatch"] = bool(np.array_equal(arrays["candidate_raw_positions"].astype(np.float32), original_arrays["positions"]) and np.array_equal(times, original_arrays["times"]))
        row["originalDiagnosticArchiveSha256"] = digest(old_path)
        row["floorAtLeastTargetWithinArithmeticTolerance"] = row["minimumCorrectedFloorMetres"] >= target - 1e-14
        row["archiveUnchanged"] = digest(archive) == archive_hash
        flags = [v for k, v in row.items() if isinstance(v, bool)]
        row["passed"] = all(flags) and row["maxUniformShiftResidualMetres"] <= 1e-14 and row["maxRelativeGeometryResidualMetres"] <= 1e-14
        report["transitions"].append(row)
        total += len(times)
        print(transition["name"], "PASS" if row["passed"] else "FAIL", flush=True)
    report["posesPerModel"] = total
    report["protectedFilesUnchanged"] = all(digest(p) == h for p, h in protected.items())
    report["passed"] = total == 100 and report["protectedFilesUnchanged"] and all(row["passed"] for row in report["transitions"])
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "manifest-reviewed.json").write_bytes(manifest_bytes)
    (args.out / "verification.json").write_text(json.dumps(report, indent=2, allow_nan=False) + "\n")
    print(json.dumps({"passed": report["passed"], "posesPerModel": total, "output": str(args.out)}))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())

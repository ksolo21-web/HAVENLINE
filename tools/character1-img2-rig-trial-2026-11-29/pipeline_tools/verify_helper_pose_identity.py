#!/usr/bin/env python3
"""Read-only comparison of a copied GLB helper against its original implementation."""
import argparse
import hashlib
import importlib.util
import json
import math
from pathlib import Path

import numpy as np


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def module(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("glbs", type=Path, nargs="+")
    parser.add_argument("--reference-helper", type=Path, required=True)
    parser.add_argument("--copied-helper", type=Path, default=Path(__file__).parent / "deps/render_glb.py")
    parser.add_argument("--rate", type=float, default=120.0)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    if args.rate < 120:
        raise ValueError("This verification requires at least 120 Hz")
    original = module(args.reference_helper, "original_glb_helper")
    copied = module(args.copied_helper, "copied_glb_helper")
    report = {
        "scope": "Helper portability identity only; not a character quality approval",
        "referenceHelper": {"path": str(args.reference_helper), "sha256": digest(args.reference_helper)},
        "copiedHelper": {"path": str(args.copied_helper), "sha256": digest(args.copied_helper)},
        "helperBytesExactlyEqual": args.reference_helper.read_bytes() == args.copied_helper.read_bytes(),
        "minimumSamplingHz": args.rate,
        "files": [],
    }
    for path in args.glbs:
        before_hash = digest(path)
        a, b = original.GLB(path), copied.GLB(path)
        item = {"path": str(path), "sha256": before_hash, "clips": []}
        cases = [(None, "Rest", np.asarray([0.0]))]
        for index, animation in enumerate(a.j.get("animations", [])):
            duration = a.duration(index)
            if duration != b.duration(index):
                raise ValueError("Helpers disagree about clip duration")
            cases.append((index, animation.get("name", str(index)), np.linspace(0, duration, math.ceil(duration * args.rate) + 1)))
        for index, name, times in cases:
            row = {"name": name, "samples": len(times), "effectiveHz": None if index is None else (len(times) - 1) / a.duration(index), "exactGlobalMatrices": True, "exactVertexPositions": True, "exactVertexNormals": True, "allFinite": True, "maxPositionDifferenceMetres": 0.0, "maxNormalDifference": 0.0}
            for time in times:
                ag, bg = a.globals(index, float(time)), b.globals(index, float(time))
                ap, an = a.pose(index, float(time))
                bp, bn = b.pose(index, float(time))
                row["exactGlobalMatrices"] &= bool(np.array_equal(ag, bg))
                row["exactVertexPositions"] &= bool(np.array_equal(ap, bp))
                row["exactVertexNormals"] &= bool(np.array_equal(an, bn))
                row["allFinite"] &= all(bool(np.isfinite(x).all()) for x in (ag, bg, ap, bp, an, bn))
                row["maxPositionDifferenceMetres"] = max(row["maxPositionDifferenceMetres"], float(np.abs(ap - bp).max()))
                row["maxNormalDifference"] = max(row["maxNormalDifference"], float(np.abs(an - bn).max()))
            item["clips"].append(row)
            print(f"{path.name}: {name}, {len(times)} samples, position delta {row['maxPositionDifferenceMetres']}", flush=True)
        item["fileBytesUnchanged"] = digest(path) == before_hash
        report["files"].append(item)
    report["passed"] = report["helperBytesExactlyEqual"] and all(
        item["fileBytesUnchanged"] and all(all(row[k] for k in ("exactGlobalMatrices", "exactVertexPositions", "exactVertexNormals", "allFinite")) for row in item["clips"])
        for item in report["files"]
    )
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(report, indent=2, allow_nan=False) + "\n")
    print(json.dumps({"passed": report["passed"], "report": str(args.out)}))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())

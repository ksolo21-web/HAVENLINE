#!/usr/bin/env python3
"""Bake/validate a SHA-bound convex support set of Godot's imported float32 GLB positions."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from scipy.spatial import ConvexHull

EXPECTED = "78e8483453aabff0a2321a85bf27c00106268133cbc82642f993fb0259c17151"

EXPECTED_IMPORTED = "2215bae6853b7561ae330c2639c6d52a644ca6175d40913b45f10b795e90f830"

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("support_bake", type=Path)
    parser.add_argument("vertices_f32", type=Path)
    parser.add_argument("authored_glb", type=Path)
    args = parser.parse_args()
    seed = json.loads(args.support_bake.read_bytes())
    raw = args.vertices_f32.read_bytes()
    if hashlib.sha256(args.authored_glb.read_bytes()).hexdigest() != EXPECTED:
        raise SystemExit("Wrong authored GLB")
    if hashlib.sha256(raw).hexdigest() != EXPECTED_IMPORTED:
        raise SystemExit("Wrong Godot-imported position stream")
    if seed.get("asset_sha256") != EXPECTED or len(raw) != 12 * seed["authored_vertex_count"]:
        raise SystemExit("Wrong verified seed or vertex count")
    cloud = np.frombuffer(raw, dtype="<f4").reshape(-1, 3).astype(np.float64)
    if not np.isfinite(cloud).all() or not all(np.any((cloud == p).all(1)) for p in seed["supports"]):
        raise SystemExit("Baked support set does not match the imported vertex stream")
    hull = ConvexHull(cloud)
    worst = max(float((cloud @ row[:3] + row[3]).max()) for row in hull.equations)
    if worst > 5e-12:
        raise SystemExit(f"Input cloud escaped hull plane enclosure: {worst}")
    seed.update(
        imported_vertex_sha256=hashlib.sha256(raw).hexdigest(),
        maximum_plane_residual=worst,
        hull_vertex_count=len(hull.vertices),
        hull_vertices=cloud[sorted(int(i) for i in hull.vertices)].tolist(),
    )
    print(json.dumps(seed, separators=(",", ":")))

if __name__ == "__main__":
    main()

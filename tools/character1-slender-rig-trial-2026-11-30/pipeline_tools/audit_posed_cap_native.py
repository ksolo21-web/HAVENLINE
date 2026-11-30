#!/usr/bin/env python3
"""Read-only precision audit of the frozen posed cap native experiment.

This records renderer failures; it does not alter normals, mesh arrays or a GLB.
The original native manifest is retained, including its invalid NaN quantiles.
"""
from pathlib import Path
import argparse
import hashlib
import json
import numpy as np

ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def descriptor(path):
    path = Path(path).resolve()
    return {"path": str(path.relative_to(ROOT)), "sha256": sha(path)}


def quantiles(values):
    values = np.asarray(values)
    return np.quantile(values, [0, .5, .9, .99, 1]).tolist() if values.size else []


def projected_pixels(points, request):
    az, el = np.deg2rad([request["angle"], request["elevation"]])
    forward = np.array([np.sin(az) * np.cos(el), np.sin(el), np.cos(az) * np.cos(el)])
    right = np.cross([0., 1., 0.], forward)
    right /= np.linalg.norm(right)
    up = np.cross(forward, right)
    width, height = request["resolution"]
    q = (points - np.asarray(request["target_gltf"])) @ np.column_stack((right, up))
    return q * [width / request["span"], -height / request["span"]] + [width / 2, height / 2]


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--diagnostic", type=Path, required=True)
    ap.add_argument("--native", type=Path, required=True)
    ap.add_argument("--out", type=Path, required=True)
    args = ap.parse_args()
    args.diagnostic = args.diagnostic.resolve()
    args.native = args.native.resolve()
    args.out = args.out.resolve()
    if args.out.exists():
        raise FileExistsError("Use a new audit output; frozen reports are not overwritten.")
    manifest_path = args.native / "manifest.json"
    manifest_bytes = manifest_path.read_bytes()
    manifest = json.loads(manifest_bytes)
    request = manifest["views"][0]["same_camera_request"]
    provenance_path = args.diagnostic / "construction_provenance.npz"
    with np.load(provenance_path, allow_pickle=False) as z:
        source_rest = z["rest_positions"]
        slots = z["slot_index_per_row"]
        boundary_rows = z["original_boundary_rows"]
        boundary_edges = z["original_boundary_edges"]
    inputs = [descriptor(manifest_path), descriptor(provenance_path)]
    cases = []
    for case in manifest["cases"]:
        name = case["variant"]
        pose_path = args.diagnostic / (name + ".npz")
        native_path = args.native / case["native_geometry_file"]
        assert sha(pose_path) == case["pose_arrays_sha256"]
        assert sha(native_path) == case["native_geometry_sha256"]
        inputs.extend([descriptor(pose_path), descriptor(native_path)])
        with np.load(pose_path, allow_pickle=False) as z:
            p, n, uv, f, caps, ancestor = [z[k] for k in
                ["positions", "normals", "uvs", "faces", "cap_face_mask", "ancestor_faces"]]
        with np.load(native_path, allow_pickle=False) as z:
            pn, nn, nuv, nf = [z[k] for k in ["positions", "corner_normals", "corner_uvs", "faces"]]
        assert np.array_equal(pn, p.astype(np.float32))
        assert np.array_equal(nf, f)
        lengths = np.linalg.norm(nn.astype(float), axis=1)
        reference = n[f.ravel()]
        bad = np.flatnonzero(lengths == 0)
        valid = lengths > 0
        assert np.all(np.isfinite(nn))
        assert np.all(np.isfinite(reference))
        angle = np.full(len(nn), np.nan)
        normalized = nn[valid].astype(float) / lengths[valid, None]
        angle[valid] = np.degrees(np.arccos(np.clip(np.einsum("ij,ij->i", normalized, reference[valid]), -1, 1)))
        original_tri = p[f]
        native_tri = pn.astype(float)[f]
        original_cross = np.cross(original_tri[:, 1] - original_tri[:, 0], original_tri[:, 2] - original_tri[:, 0])
        native_cross = np.cross(native_tri[:, 1] - native_tri[:, 0], native_tri[:, 2] - native_tri[:, 0])
        area64 = np.linalg.norm(original_cross, axis=1)
        area32 = np.linalg.norm(native_cross, axis=1)
        collapsed = np.flatnonzero(area32 == 0)
        flipped = np.flatnonzero(np.einsum("ij,ij->i", original_cross, native_cross) < 0)
        pixels = projected_pixels(p, request)
        rows = np.unique(f.ravel()[bad])
        bad_faces = np.unique(bad // 3)

        def face_record(fi):
            fi = int(fi)
            return {"face": fi, "original_cap_ancestor": int(ancestor[fi]), "is_cap": bool(caps[fi]),
                    "rows": f[fi].tolist(), "source_positions_m": source_rest[f[fi]].tolist(),
                    "posed_positions_m": p[f[fi]].tolist(), "native_float32_positions_m": pn[f[fi]].tolist(),
                    "double_area_float64_m2": float(area64[fi]), "double_area_native_float32_m2": float(area32[fi]),
                    "pixel_bounds": [pixels[f[fi]].min(0).tolist(), pixels[f[fi]].max(0).tolist()]}

        case_report = {
            "variant": name, "pose": descriptor(pose_path), "native_geometry": descriptor(native_path),
            "native_positions_exact_float32_conversion": True, "native_faces_exact": True,
            "positions_max_component_quantization_m": float(np.abs(pn.astype(float) - p).max()),
            "uv_max_component_quantization": float(np.abs(nuv.astype(float) - uv[f.ravel()].astype(float)).max()),
            "input_normal_unit_error_max": float(np.abs(np.linalg.norm(n, axis=1) - 1).max()),
            "native_normal_values_all_finite": True,
            "native_zero_normal_corner_count": len(bad),
            "native_zero_normal_corner_indices": bad.tolist(),
            "native_zero_normal_row_count": len(rows),
            "native_zero_normal_rows": [{"row": int(row), "slot_index": int(slots[row]),
                "is_fixed_boundary": bool(row in boundary_rows), "source_position_m": source_rest[row].tolist(),
                "posed_position_m": p[row].tolist(), "pixel_xy": pixels[row].tolist(),
                "input_normal": n[row].tolist(), "native_corner_normals": nn[np.flatnonzero(f.ravel() == row)].tolist()}
                for row in rows],
            "native_zero_normal_faces": [face_record(fi) for fi in bad_faces],
            "native_zero_normals_on_noncap_corners": int(np.count_nonzero(~caps[bad // 3])),
            "valid_normal_angle_degrees_quantiles_all": quantiles(angle[valid]),
            "valid_normal_angle_degrees_quantiles_cap": quantiles(angle[valid & np.repeat(caps, 3)]),
            "valid_normal_angle_degrees_quantiles_noncap": quantiles(angle[valid & ~np.repeat(caps, 3)]),
            "native_float32_collapsed_triangle_count": len(collapsed),
            "native_float32_collapsed_triangles": [face_record(fi) for fi in collapsed],
            "native_float32_collapsed_noncap_count": int(np.count_nonzero(~caps[collapsed])),
            "native_float32_reversed_triangle_count": len(flipped),
            "native_float32_reversed_triangles": [face_record(fi) for fi in flipped],
            "native_zero_normal_faces_overlapping_collapsed_faces": np.intersect1d(bad_faces, collapsed).tolist(),
            "cap_double_area_m2_quantiles_float64": quantiles(area64[caps]),
            "cap_double_area_m2_quantiles_native_float32": quantiles(area32[caps]),
            "actual_normal_correspondence_complete": len(bad) == 0,
            "interpretation": "Zero native normals are real failed corner values. They do not coincide with the collapsed native triangles in these outputs; their root cause is not established. These sparse failures do not themselves explain every visible strip."
        }
        cases.append(case_report)
    assert all(sha(ROOT / item["path"]) == item["sha256"] for item in inputs)
    result = {"status": "READ_ONLY_NATIVE_PRECISION_AUDIT_DIAGNOSTIC_FAILURES_RETAINED", "code": descriptor(__file__),
              "inputs": inputs, "same_camera_request": request,
              "native_manifest_contains_nonstandard_nan": b"NaN" in manifest_bytes,
              "native_manifest_unchanged": True, "all_inputs_unchanged": True,
              "original_fixed_boundary_row_count": len(boundary_rows),
              "original_boundary_rest_y_span_m_quantiles": quantiles(np.abs(source_rest[boundary_edges[:, 1], 1] - source_rest[boundary_edges[:, 0], 1])),
              "cases": cases, "quality_approval": "NOT_PROVIDED",
              "limits": ["One posed-only L-palm view; no motion, rest skin, export or whole-hand claim.",
                         "Native float32 precision and corner-normal failures are not repaired or discarded.",
                         "Coarse and refined controls use different interior normal construction; their rendering comparison is not position-only.",
                         "The two refined variants both retain the visible flat ledges in reviewed PBR and neutral images; independent appearance and collision dispositions are separate."]}
    args.out.mkdir(parents=True)
    (args.out / "report.json").write_text(json.dumps(result, indent=2, allow_nan=False) + "\n")
    lines = ["# Posed cap native precision audit", "", "This is a read-only audit of the first failed posed-only curvature trial. No geometry, normal, source GLB, image or previous manifest was changed.", "",
             "| Variant | Zero native normal corners | Float32 collapsed cap triangles | Reversed native cap triangles |", "|---|---:|---:|---:|"]
    for c in cases:
        lines.append(f"| {c['variant']} | {c['native_zero_normal_corner_count']} | {c['native_float32_collapsed_triangle_count']} | {c['native_float32_reversed_triangle_count']} |")
    lines += ["", "Every native position equals the supplied pose converted to float32, and every face index is exact. The refined outputs contain actual zero corner normals, so complete native normal correspondence is not verified. Those corners lie on nondegenerate faces and do not coincide with the separately collapsed triangles. The earlier direct-causation hypothesis was not supported.", "",
              "All zero-normal and collapsed-triangle witnesses, their original cap ancestors, actual source/posed positions and same-camera pixel bounds are retained in report.json. No affected noncap corner or collapsed noncap triangle was found. The original native manifest's NaN angle quantiles remain untouched; this report supplies finite-only quantiles while separately counting every invalid corner.", "",
              "The zero-bevel and rounded native comparisons both retain the three projecting bands. The rounded case also shows rough boundary shading. This diagnostic is not selected for production. The coarse baseline uses the normal-v02 field, while refined interiors use area-weighted normals; the difference is not an isolated position-only comparison. Independent fixed-boundary and contact classification remains separate.", ""]
    (args.out / "Native-Precision-Audit.md").write_text("\n".join(lines))
    print(json.dumps({"report": descriptor(args.out / "report.json"),
                      "cases": [{k: c[k] for k in ["variant", "native_zero_normal_corner_count", "native_float32_collapsed_triangle_count", "native_float32_reversed_triangle_count"]} for c in cases]}))


if __name__ == "__main__":
    main()

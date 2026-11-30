#!/usr/bin/env python3
"""Freeze exact existing hand targets/endpoints for a bounded geometry study.

This extracts existing selected faces and documented source witnesses only.
It does not grow a spatial exclusion, select new pad regions, or modify a model.
"""
from pathlib import Path
import argparse
import hashlib
import json
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "pipeline_tools/deps"))
from render_glb import GLB

BASE = ROOT / "evidence/rig_v05/functional_thumb_opposition"


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def desc(path):
    path = Path(path).resolve()
    return {"path": str(path.relative_to(ROOT)), "sha256": sha(path)}


def array_sha(values):
    return hashlib.sha256(np.ascontiguousarray(values).tobytes()).hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--out", type=Path, required=True)
    args = ap.parse_args()
    args.out = args.out.resolve()
    if args.out.exists():
        raise FileExistsError("Do not overwrite a frozen protection inventory.")
    paths = {
        "original_source": ROOT / "source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb",
        "export": ROOT / "local_rig/character1-slender-rig-v07.glb",
        "diagnostic_baseline": ROOT / "evidence/rig_v07/cap_normal_repair/v02/cap-normal-trial.glb",
        "repair": ROOT / "local_rig/hand_repair_append_arrays_v02.npz",
        "exported_contract": ROOT / "evidence/rig_v07/exported_functional_contract/report.json",
        "hand_contract": BASE / "integration_hand_mcp_v03/helper_contract.json",
        "motion_keys": BASE / "hand_ranges_keys_v01/motion-keys.npz",
        "anatomy": ROOT / "evidence/anatomy_fit/hand-landmarks-and-webs.json",
        "source_pad_witnesses": ROOT / "evidence/rig_v05/thumb_cmc_spherical_diagnosis/path_classification/report.json",
        "little_endpoint": BASE / "little_side_opposition_v02/report.json",
        "pad_fit_pool": BASE / "endpoints_v02/source_pad_patches.json",
        "fist_fit_pool": BASE / "relaxed_fist_endpoint/source_patches.json"
    }
    expected = {
        "original_source": "a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634",
        "export": "7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f",
        "diagnostic_baseline": "415741740b4dc3e89bf99afe95338777eef3afb257b9b836aae32fce0d172c3f",
        "repair": "016d2e46fb6f1dd20e2005f2dcfe0c64f037e28651e16949bf58ca85720eba9a",
        "exported_contract": "8c968a6476063c1bbc679b5664613838740afb6872b1840bed77c553b121bf69",
        "hand_contract": "93c5f0bbb4233ba6ce2e0a2723af5a2ed558503082017d4948475e3e683e6fee",
        "motion_keys": "5b60a2d10eb36dd66dd2f743aa072585ce69016bcd78600325f7a905263c0a5b",
        "anatomy": "f0961b2f814c44a52d1de7f4866943ecae9427152e127a14f380cf7016d9515f",
        "source_pad_witnesses": "2d3c1700648d572e7aba741d62d1a5e0a66a262eceb92a28ce394cbd8fa2c9fa",
        "little_endpoint": "cc35ee0e6be2fb6592780aad27dcc24fc6d182e83c87f2067a598c9d816d85ba",
        "pad_fit_pool": "6ee81faed606f544f00c3d2504df5386111ea3e270702ee714b18ff13025c523"
    }
    for key, value in expected.items():
        assert sha(paths[key]) == value, key
    inputs = {key: desc(path) for key, path in paths.items()}
    source, model, baseline = [GLB(paths[key]) for key in ["original_source", "export", "diagnostic_baseline"]]
    n_original = len(source.pos)
    assert n_original == 100351 and len(source.faces) == 180532
    assert len(model.pos) == 104582 and len(model.faces) == 185450
    assert np.array_equal(model.pos[:n_original], source.pos)
    assert np.array_equal(model.uv[:n_original], source.uv)
    for key in ["pos", "faces", "joints", "weights", "ibm"]:
        assert np.array_equal(getattr(model, key), getattr(baseline, key)), key
    with np.load(paths["repair"], allow_pickle=False) as z:
        removed = z["removed_face_ids"]
        new_faces = z["new_faces"]
        cap_flags = z["new_face_is_inner_wall"]
    keep = np.ones(len(source.faces), bool)
    keep[removed] = False
    retained = np.flatnonzero(keep)
    assert np.array_equal(model.faces[:len(retained)], source.faces[retained])
    assert np.array_equal(model.faces[len(retained):], new_faces)
    source_to_current_face = np.full(len(source.faces), -1, np.int64)
    source_to_current_face[retained] = np.arange(len(retained))
    cap_mask = np.r_[np.zeros(len(retained), bool), cap_flags]
    exported = json.loads(paths["exported_contract"].read_text())
    little = json.loads(paths["little_endpoint"].read_text())
    pads = json.loads(paths["source_pad_witnesses"].read_text())["sourcePadWitnesses"]
    anatomy = json.loads(paths["anatomy"].read_text())
    assert anatomy["source_sha256"] == expected["original_source"]
    animation = next(i for i, a in enumerate(model.j["animations"]) if a["name"] == "HandRanges")
    diagnostic_animation = next(i for i, a in enumerate(model.j["animations"]) if a["name"] == "FingerProbe")
    poses = {}
    for label, clip, time in [("index_peak", animation, 5.75), ("fist_peak", animation, 2.7),
                              ("little_side_peak", animation, 6.85), ("diagnostic_FingerProbe_7p1", diagnostic_animation, 7.1)]:
        poses[label] = {"clip": model.j["animations"][clip]["name"], "time_s": time,
                        "arrays": model.pose(clip, time)}
    baseline_p, baseline_n = baseline.pose(diagnostic_animation, 7.1)
    assert np.array_equal(baseline_p, poses["diagnostic_FingerProbe_7p1"]["arrays"][0])
    selected = []

    def selected_face(case, side, role, current_face, clip, time, reference_position=None):
        fi = int(current_face)
        assert fi < len(retained) and not cap_mask[fi]
        rows = model.faces[fi]
        assert np.all(rows < n_original)
        original_face = int(retained[fi])
        assert np.array_equal(source.faces[original_face], rows)
        p, _ = model.pose(animation, time) if not any(v["time_s"] == time for v in poses.values()) else next(v["arrays"] for v in poses.values() if v["clip"] == clip and v["time_s"] == time)
        bary = np.full(3, 1 / 3)
        point = bary @ p[rows]
        if reference_position is not None:
            assert np.linalg.norm(point - np.asarray(reference_position)) < 1e-14
        selected.append({"case": case, "side": side, "role": role, "v07_face_id": fi,
                         "original_source_face_id": original_face, "original_and_v07_rows": rows.tolist(),
                         "barycentric": bary.tolist(), "clip": clip, "time_s": time,
                         "rest_centroid_m": (bary @ model.pos[rows]).tolist(), "actual_exported_centroid_m": point.tolist(),
                         "origin": "Exact previously selected target triangle; no neighborhood expansion."})

    for case in exported["functional_contact_patches"]:
        for k, face in enumerate(case["selected_face_ids"]):
            selected_face(case["case"], case["side"], "thumb_pad" if k == 0 else "target_pad",
                          face, "HandRanges", case["time_s"], case["actual_centers_m"][k])
    for case in little["samePointMotionEvidence"]:
        for k, face in enumerate(case["closestSelectedPadCentroids"]["selectedFaceIds"]):
            selected_face("toward_little", case["side"], "thumb_pad" if k == 0 else "little_pad",
                          face, "HandRanges", 6.85)

    witnesses = []

    def source_witness(label, side, digit, value, origin):
        original_face = int(value["face_id"])
        rows = np.asarray(value["vertex_ids"], np.int64)
        bary = np.asarray(value["barycentric"], float)
        assert np.array_equal(source.faces[original_face], rows)
        fi = int(source_to_current_face[original_face])
        assert fi >= 0 and np.array_equal(model.faces[fi], rows)
        reconstructed = bary @ source.pos[rows].astype(float)
        residual = float(np.linalg.norm(reconstructed - np.asarray(value["position"])))
        assert residual < 1e-12
        witnesses.append({"label": label, "side": side, "digit": digit, "origin": origin,
                          "original_source_face_id": original_face, "v07_face_id": fi,
                          "original_and_v07_rows": rows.tolist(), "barycentric": bary.tolist(),
                          "rest_position_m": reconstructed.tolist(), "source_record_reconstruction_error_m": residual,
                          "same_point_exported_positions_m": {name: (bary @ pose["arrays"][0][rows]).tolist() for name, pose in poses.items()}})

    for side, records in pads.items():
        for digit, value in records.items():
            source_witness("source_pad_" + digit, side, digit, value,
                           "Existing sourcePadWitnesses; Thumb/Little pair is used by the accepted toward-Little same-point metric. Index witness is retained from the same accepted source-pad inventory.")
    endpoints = []
    for side, hand in anatomy["hands"].items():
        for digit, record in hand["digits"].items():
            tip = record["joints"]["tip"]
            row = int(tip["vertex_id"])
            assert np.array_equal(source.pos[row], tip["position"])
            assert np.array_equal(model.pos[row], source.pos[row])
            for base in (["CMC", "MCP"] if digit == "thumb" else ["MCP"]):
                for k, witness in enumerate(record["joints"][base]["surface_witnesses"]):
                    source_witness("length_base_" + base + "_bracket_" + str(k), side, digit, witness,
                                   "Existing fitted base surface bracket from the source anatomy record; no new joint or surface landmark.")
            base_labels = ["CMC", "MCP"] if digit == "thumb" else ["MCP"]
            endpoints.append({"side": side, "digit": digit, "original_source_row": row, "v07_row": row,
                              "rest_tip_m": model.pos[row].tolist(), "tip_definition": tip["method"],
                              "fitted_base_positions_m": {label: record["joints"][label]["position"] for label in base_labels},
                              "rest_base_to_tip_distances_m": {label: float(np.linalg.norm(model.pos[row] - record["joints"][label]["position"])) for label in base_labels},
                              "same_tip_exported_positions_m": {name: pose["arrays"][0][row].tolist() for name, pose in poses.items()},
                              "existing_source_length_fields": {k: v for k, v in record.items() if "length_source_units" in k},
                              "base_note": "A fitted center is not itself a surface vertex. Its already-recorded palmar/dorsal barycentric brackets are inventoried separately."})
    exact_faces = np.unique([x["v07_face_id"] for x in selected + witnesses])
    tip_rows = np.asarray([x["v07_row"] for x in endpoints], np.int64)
    protected_rows = np.unique(np.r_[model.faces[exact_faces].ravel(), tip_rows])
    assert np.all(protected_rows < n_original)
    assert not np.any(cap_mask[exact_faces])
    # The selected diagnostic baseline includes the earlier UV-v02 cap-only
    # chart trial. That declared attribute change is outside these targets.
    assert np.array_equal(model.uv[protected_rows], baseline.uv[protected_rows])
    assert np.array_equal(baseline_n[protected_rows], poses["diagnostic_FingerProbe_7p1"]["arrays"][1][protected_rows])
    pools = []
    for key, digits in [("pad_fit_pool", None), ("fist_fit_pool", ["outer_fist"])]:
        for side, groups in json.loads(paths[key].read_text()).items():
            for digit, group in groups.items():
                if digits is not None and digit not in digits:
                    continue
                fi = np.asarray(group["finalFaceIds"], np.int64)
                assert np.all(fi < len(retained))
                assert np.array_equal(retained[fi], group["sourceFaceIds"])
                pools.append({"source": key, "side": side, "name": digit, "v07_face_ids": fi.tolist(),
                              "original_source_face_ids": retained[fi].tolist(), "selection": group["selection"],
                              "status": "CONTEXT_ONLY_EXISTING_FIT_SEARCH_DOMAIN; not automatically added to the protection set."})
    args.out.mkdir(parents=True)
    arrays = {"protected_rows": protected_rows, "protected_faces": exact_faces,
              "protected_face_rows": model.faces[exact_faces], "protected_original_source_face_ids": retained[exact_faces],
              "protected_rest_positions": model.pos[protected_rows], "protected_original_source_positions": source.pos[protected_rows],
              "protected_normals": model.norm[protected_rows], "protected_uvs": model.uv[protected_rows],
              "protected_joint_indices": model.joints[protected_rows], "protected_weights": model.weights[protected_rows],
              "tip_rows": tip_rows, "source_original_to_v07_row": np.arange(n_original, dtype=np.int64)}
    for name, pose in poses.items():
        arrays[name + "_positions"] = pose["arrays"][0][protected_rows]
        arrays[name + "_normals"] = pose["arrays"][1][protected_rows]
    archive = args.out / "protected_functional_sets.npz"
    np.savez_compressed(archive, **arrays)
    result = {"status": "FROZEN_READ_ONLY_EXISTING_FUNCTIONAL_TARGET_INVENTORY",
              "scope": "Selected accepted functional target faces, same-source pad barycentric witnesses, and already-measured digit-length tips/base brackets only; no new spatial exclusion or dilation.",
              "inputs": inputs, "code": desc(__file__), "arrays": desc(archive),
              "source_row_correspondence": {"original_count": n_original, "mapping": "Original accessor row i is exactly v07 row i for 0 <= i < 100351.",
                                            "original_positions_exact_prefix": True, "original_uvs_exact_prefix": True,
                                            "retained_original_faces": len(retained), "deleted_original_faces": len(removed),
                                            "retained_original_face_ids_sha256": array_sha(retained)},
              "pose_samples": {name: {k: v for k, v in pose.items() if k != "arrays"} for name, pose in poses.items()},
              "selected_functional_target_faces": selected, "fixed_source_barycentric_witnesses": witnesses,
              "digit_length_endpoints": endpoints, "existing_fit_search_domains_context_only": pools,
              "protected_face_count": len(exact_faces), "protected_row_count": len(protected_rows),
              "protected_v07_face_ids": exact_faces.tolist(), "protected_original_source_face_ids": retained[exact_faces].tolist(),
              "protected_original_and_v07_rows": protected_rows.tolist(),
              "diagnostic_FingerProbe_7p1_baseline_matches_v07_geometry_exactly": True,
              "protected_diagnostic_normals_match_v07_exactly": True,
              "protected_diagnostic_uvs_match_v07_exactly": True,
              "protection_semantics": ["Keep actual selected target triangles, fixed barycentric witness triangles and exact tip vertices unchanged. The NPZ union is their support rows, with no radius or extra neighbor ring.",
                                       "The original face number namespace and current v07 face number namespace are distinct; all mappings are explicit.",
                                       "Search pools are retained for provenance only and do not silently enlarge the hard protection set.",
                                       "Preserving a previously measured centroid gap is not a claim of literal contact or complete surface clearance.",
                                       "Toward-Little remains an opposition/reach test; literal Thumb-to-Little contact is not claimed."],
              "all_inputs_unchanged": all(sha(paths[k]) == v["sha256"] for k, v in inputs.items()),
              "quality_approval": "NOT_PROVIDED; this is an integrity inventory."}
    assert result["all_inputs_unchanged"]
    report = args.out / "inventory.json"
    report.write_text(json.dumps(result, indent=2, allow_nan=False) + "\n")
    print(json.dumps({"inventory": desc(report), "arrays": desc(archive), "protected_faces": len(exact_faces),
                      "protected_rows": len(protected_rows), "selected_targets": len(selected),
                      "barycentric_witnesses": len(witnesses), "exact_tip_rows": len(tip_rows)}))


if __name__ == "__main__":
    main()

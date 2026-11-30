"""Bind the independent v05 Run diagnosis and virtual C review to actual files."""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "pipeline_tools/deps"))
from render_glb import GLB

SHA = "52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838"

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def asset_record(path):
    path = Path(path)
    return {"path": str(path.relative_to(ROOT)), "sha256": digest(path)}

candidate = ROOT / "local_rig/character1-slender-rig-v05.glb"
assert digest(candidate) == SHA
model = GLB(candidate)
source_context = ROOT / "evidence/rig_v05/garment_builder_review/virtual_support/C_Run_finite_face_context.json"
context = json.loads(source_context.read_text())
verified = []
for pose in context["poses"]:
    path = source_context.parent / f"C_Run_{pose['time_s']:.3f}_surface.npz"
    assert digest(path) == pose["npz_sha256"]
    arrays = np.load(path)
    assert np.array_equal(arrays["faces"], model.faces)
    fa, fb = pose["pair"]
    a, b = arrays["positions"][model.faces[[fa, fb]]]
    assert np.array_equal(a, np.asarray(pose["posed_coat_triangle"]))
    assert np.array_equal(b, np.asarray(pose["posed_trouser_triangle"]))
    normal = np.cross(b[1] - b[0], b[2] - b[0])
    normal /= np.linalg.norm(normal)
    distances = (a - b[0]) @ normal
    projected = a - distances[:, None] * normal
    coordinates = np.linalg.lstsq(np.stack([b[1]-b[0], b[2]-b[0]], axis=1),
                                 (projected - b[0]).T, rcond=None)[0].T
    bary_b = np.column_stack([1. - coordinates.sum(axis=1), coordinates])
    # Clip the projected A triangle by the finite B barycentric halfplanes.
    # Each vertex carries A barycentrics, B barycentrics and signed distance.
    polygon = [np.r_[np.eye(3)[i], bary_b[i], distances[i]] for i in range(3)]
    for component in range(3, 6):
        clipped = []
        if not polygon:
            break
        previous = polygon[-1]
        for current in polygon:
            before, after = previous[component], current[component]
            if (before >= 0.) != (after >= 0.):
                t = before / (before - after)
                clipped.append(previous + t*(current-previous))
            if after >= 0.:
                clipped.append(current)
            previous = current
        polygon = clipped
    assert len(polygon) >= 3
    polygon = np.asarray(polygon)
    assert polygon[:, :6].min() >= -2e-12
    assert np.max(np.abs(polygon[:, :3].sum(axis=1)-1.)) < 2e-12
    assert np.max(np.abs(polygon[:, 3:6].sum(axis=1)-1.)) < 2e-12
    recovered_a = polygon[:, :3] @ a
    recovered_b = polygon[:, 3:6] @ b
    residual = np.max(np.abs(recovered_a - recovered_b - polygon[:, 6, None]*normal))
    assert residual < 2e-12
    minimum, maximum = float(polygon[:, 6].min()), float(polygon[:, 6].max())
    supplied = pose["coat_to_trouser_finite_face"]
    errors = [abs(minimum-supplied["minimum"]["signed_normal_distance_m"]),
              abs(maximum-supplied["maximum"]["signed_normal_distance_m"])]
    assert max(errors) < 1e-10
    rest_a, rest_b = model.pos[model.faces[[fa, fb]]].astype(np.float64)
    verified.append({
        "time_s": pose["time_s"], "virtual_array": asset_record(path),
        "pair": [fa, fb], "source_centroid_separation_m": float(np.linalg.norm(rest_a.mean(axis=0)-rest_b.mean(axis=0))),
        "posed_coat_centroid": a.mean(axis=0).tolist(),
        "posed_trouser_centroid": b.mean(axis=0).tolist(),
        "opposing_oriented_triangle_normal": normal.tolist(),
        "finite_projection_signed_minimum_m": minimum,
        "finite_projection_signed_maximum_m": maximum,
        "finite_polygon_vertex_count": len(polygon),
        "barycentric_coordinate_reconstruction_residual_m": float(residual),
        "supplied_report_maximum_distance_error_m": max(errors),
        "classification": "Separate original blue coat and dark trouser regions cross after posing; not a shared-neighbor fold.",
    })

verification = {
    "base_candidate_sha256": SHA, "status": "LOCAL_CONTEXT_INDEPENDENTLY_RECOMPUTED",
    "release_approval": False, "builder_context": asset_record(source_context),
    "method": "Independent least-squares projected barycentrics and Sutherland-Hodgman clipping of projected A against finite B; exact frozen arrays, original triangle ordering.",
    "limits": "Signed local finite-face offsets, not global volume depth or a sufficient corrective displacement. Full changed-surface scans remain failed.",
    "poses": verified,
}
(HERE / "virtual_coat_c/finite-context-independent-verification.json").write_text(json.dumps(verification, indent=2)+"\n")

manifest = json.loads((HERE / "run-style-manifest.json").read_text())
assert manifest["sha256"] == SHA
inspected = []
for clip in manifest["clips"]:
    for view, sheet in zip(clip["views"], clip["sheets"]):
        inspected.append({"clip": clip["name"], "view": view,
                          "chronological_frames_inspected": clip["frames_per_view"],
                          **asset_record(sheet)})
assert len(inspected) == 8
record = {
    "candidate_sha256": SHA,
    "scope": "Targeted Run kinematic/style diagnosis, plus provisional C coat and half-angle knee review; not a release gate completion.",
    "status": "TRAJECTORY_REVISION_RECOMMENDED_AND_PHYSICAL_REPAIRS_REQUIRED",
    "score": None, "release_approved": False,
    "inspected_render_sequences": inspected,
    "total_actual_frames_inspected": sum(x["chronological_frames_inspected"] for x in inspected),
    "real_time_video_playback_claimed": False,
    "measurements": [asset_record(HERE / name) for name in ["run-kinematics.json", "run-reach-envelope.json"]],
    "reports": [asset_record(HERE / name) for name in ["Run-Style-Kinematics-Independent-Review.md", "Virtual-Coat-C-Independent-Review.md"]],
    "provisional_knee_views": {**asset_record(ROOT / "evidence/rig_v05/knee_midbend_fit/renders/knee-midbend-four-sides.jpg"),
                              "actual_views_inspected": 8,
                              "disposition": "Rounded padding and readable pads at both deep Run peaks. Useful provisional mechanics; no frozen or full-cycle approval."},
    "provisional_coat_views": [{**asset_record(source_context.parent / f"C_Run_{t:.3f}_four_views.jpg"),
                               "actual_views_inspected": 4} for t in [.2, .6]],
    "next_frozen_gate": [
        "Verify source identity, bounded repaired geometry, current export hash and all helper/weight changes.",
        "Repeat v05 connected-return edge witnesses, prior thumb, elbow/knee, hand-root and whole affected-surface contacts.",
        "Keep boot faces150901/151296 plus neighboring shaft surfaces at four gait poses and four raw blends; then inspect all complete clips.",
        "Recompute current Run/Forward hips, stance/swing knee flexion, reach and actual sole contact/slip after any trajectory revision.",
        "Regenerate coat C witnesses70574/98484 and67289/95283 against changed motion; no reuse of virtual poses as export approval.",
        "Complete all actual part/joint/clip checks, full motion sequences and explicit transition scope before scoring or release.",
    ],
    "candidate_unchanged_at_finish": digest(candidate) == SHA,
}
(HERE / "run-style-review-checkpoint.json").write_text(json.dumps(record, indent=2)+"\n")
checkpoint_path = HERE / "review-checkpoint.json"
checkpoint = json.loads(checkpoint_path.read_text())
checkpoint["targeted_run_style_review"] = {
    "record": "critic_evidence/rig_v05/run-style-review-checkpoint.json",
    "clips": ["Run", "RunForward"], "sequences": 8, "actual_frames": 384,
    "all_mandatory_cycle_checks_completed": False,
    "result": "Phase-dependent posture/trajectory revision recommended; do not cap anatomical range to conceal failure.",
}
checkpoint_path.write_text(json.dumps(checkpoint, indent=2)+"\n")
print(json.dumps({"local_context_poses_verified": len(verified), "chronological_frames_inspected": record["total_actual_frames_inspected"],
                  "release_approved": False, "candidate_unchanged": record["candidate_unchanged_at_finish"]}, indent=2))

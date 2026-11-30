"""Independent read-only verification of the exact garment seam proposal."""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = HERE / "structural_coat_review"
proposal_path = ROOT / "evidence/garment_seam_proposal/v01/proposal.npz"
source_path = ROOT / "local_rig/hand_repair_candidate_v02.glb"
original_path = ROOT / "source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb"
sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(source_path) == "fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929"
assert sha(original_path) == "a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634"
sys.path.insert(0, str(ROOT / "pipeline_tools/deps"))
from render_glb import GLB
model = GLB(source_path)
proposal = np.load(proposal_path)
bind = np.load(ROOT / "local_rig/repaired_rig_v03_correctives/bind_mesh.npz")
for name in ["positions", "triangles", "original_to_unique"]:
    assert np.array_equal(proposal[name], bind[name]), name
p = proposal["positions"].astype(np.float64)
tri = proposal["triangles"]
mapping = proposal["original_to_unique"]
layer = proposal["face_layer"]
assert np.array_equal(mapping[model.faces], tri)
assert np.array_equal(p[tri], model.pos[model.faces])
assert set(layer.tolist()) == {0, 1}
assert len(layer) == len(tri)
edge_rows = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
edges, inverse, counts = np.unique(np.sort(edge_rows, axis=1), axis=0, return_inverse=True, return_counts=True)
assert (counts == 2).all()
face_ids = np.tile(np.arange(len(tri)), 3)
order = np.argsort(inverse, kind="stable")
incident = face_ids[order].reshape(-1, 2)
assert np.array_equal(np.sort(edge_rows[order], axis=1)[::2], edges)
cross = layer[incident[:, 0]] != layer[incident[:, 1]]
actual_cut = edges[cross]
declared = np.unique(np.sort(proposal["boundary_edges"], axis=1), axis=0)
assert np.array_equal(actual_cut, declared)
loop_keys = sorted(k for k in proposal.files if k.startswith("loop_"))
assert loop_keys == ["loop_0"]
loop = proposal["loop_0"]
assert len(np.unique(loop)) == len(loop) == 188
loop_edges = np.sort(np.column_stack([loop, np.roll(loop, -1)]), axis=1)
assert np.array_equal(np.unique(loop_edges, axis=0), declared)
degree = np.bincount(actual_cut.ravel(), minlength=len(p))
assert (degree[loop] == 2).all()
assert np.count_nonzero(degree) == len(loop)

layers = []
for value, name in [(1, "upper assembly including coat"), (0, "trousers and lower body")]:
    face_set = np.flatnonzero(layer == value)
    local = np.full(len(tri), -1, np.int64)
    local[face_set] = np.arange(len(face_set))
    same = incident[(layer[incident] == value).all(axis=1)]
    adj = coo_matrix((np.ones(len(same)*2),
                      (np.r_[local[same[:, 0]], local[same[:, 1]]],
                       np.r_[local[same[:, 1]], local[same[:, 0]]])),
                     shape=(len(face_set), len(face_set))).tocsr()
    components, labels = connected_components(adj, directed=False)
    assert components == 1
    layers.append({"layer": value, "name": name, "faces": len(face_set),
                   "edge_connected_components": int(components),
                   "open_edges_after_declared_split_before_closure": len(actual_cut),
                   "original_vertex_rows_referenced": len(np.unique(model.faces[face_set]))})

upper_vertices = np.unique(tri[layer == 1])
lower_vertices = np.unique(tri[layer == 0])
common = np.intersect1d(upper_vertices, lower_vertices)
assert np.array_equal(common, np.sort(loop))
shared_accessor = np.intersect1d(np.unique(model.faces[layer == 1]), np.unique(model.faces[layer == 0]))

# Validate coherent source winding along the boundary of the upper piece.
source_oriented = edge_rows[order].reshape(-1, 2, 2)[cross]
inc = incident[cross]
upper_index = np.argmax(layer[inc], axis=1)
oriented_upper = source_oriented[np.arange(len(inc)), upper_index]
oriented_set = {tuple(x) for x in oriented_upper.tolist()}
forward = sum((int(a), int(b)) in oriented_set for a, b in zip(loop, np.roll(loop, -1)))
assert forward in [0, len(loop)]

# Geometric simplicity of the actual existing-edge loop: non-neighbor segments.
a = p[loop]
b = p[np.roll(loop, -1)]
ii, jj = np.triu_indices(len(loop), 2)
keep = ~((ii == 0) & (jj == len(loop)-1))
ii, jj = ii[keep], jj[keep]
u, v, w = b[ii]-a[ii], b[jj]-a[jj], a[ii]-a[jj]
aa = np.einsum("ij,ij->i", u, u)
bb = np.einsum("ij,ij->i", u, v)
cc = np.einsum("ij,ij->i", v, v)
dd = np.einsum("ij,ij->i", u, w)
ee = np.einsum("ij,ij->i", v, w)
den = aa*cc-bb*bb
s = np.divide(bb*ee-cc*dd, den, out=np.zeros_like(den), where=np.abs(den)>1e-20)
t = np.divide(aa*ee-bb*dd, den, out=np.zeros_like(den), where=np.abs(den)>1e-20)
inside = (np.abs(den)>1e-20) & (s>=0.) & (s<=1.) & (t>=0.) & (t<=1.)
interior = np.sum((w+s[:,None]*u-t[:,None]*v)**2, axis=1)
interior[~inside] = np.inf
def point_segment(point, start, end):
    delta = end-start
    amount = np.einsum("ij,ij->i", point-start, delta)/np.einsum("ij,ij->i", delta, delta)
    amount = np.clip(amount, 0, 1)
    return np.sum((point-start-amount[:,None]*delta)**2, axis=1)
dist2 = np.min(np.stack([interior, point_segment(a[ii],a[jj],b[jj]),
                         point_segment(b[ii],a[jj],b[jj]), point_segment(a[jj],a[ii],b[ii]),
                         point_segment(b[jj],a[ii],b[ii])]), axis=0)
best = int(np.argmin(dist2))
minimum_separation = float(np.sqrt(dist2[best]))
assert minimum_separation > 1e-8

views = ["front", "right", "back", "left", "under_front", "under_back"]
record = {
    "status": "SEAM_PARTITION_PASSED_FOR_BOUNDED_PROTOTYPE_CONSTRUCTION_ONLY",
    "proposal_sha256": sha(proposal_path), "repaired_geometry_basis_sha256": sha(source_path),
    "original_meshy_source_sha256": sha(original_path),
    "rig_release_approved": False, "rig_score": None,
    "positions_triangles_mapping_exact_to_frozen_basis": True,
    "existing_face_count": len(tri), "all_existing_faces_partitioned_exactly_once": True,
    "closed_loop_count": len(loop_keys), "loop_vertices": len(loop), "loop_edges": len(actual_cut),
    "vertex_degree": 2, "loop_length_m": float(np.linalg.norm(b-a, axis=1).sum()),
    "loop_bounds": [a.min(axis=0).tolist(), a.max(axis=0).tolist()],
    "loop_source_winding_consistent": True,
    "minimum_non_neighbor_segment_distance_m": minimum_separation,
    "closest_non_neighbor_segment_endpoint_ids": [loop[[ii[best],(ii[best]+1)%len(loop)]].tolist(),loop[[jj[best],(jj[best]+1)%len(loop)]].tolist()],
    "piece_inventory_before_closure": layers,
    "shared_position_vertices_outside_loop": 0,
    "currently_shared_accessor_rows_needing_layer_specific_handling": len(shared_accessor),
    "shared_accessor_rows": shared_accessor.tolist(),
    "actual_overlays_inspected": [{"view": v, "sha256": sha(proposal_path.parent/f"{v}-overlay.png")} for v in views],
    "visual_disposition": "The six views place the split on the inward coat/navy-trouser attachment; outer rim, panels, pockets and belt remain on the upper side. The underside edge is visible and locally faceted, so lining/continuation must handle that edge cleanly. No blocking partition error observed.",
    "construction_constraints": [
        "Preserve every original triangle corner position, normal, UV, material and winding; append duplicates and explicit interior faces only.",
        "Use layer-aware bind/weld keys. A global exact-position weld would silently rejoin the two coincident seam copies.",
        "Each separated piece has one188-edge open loop until explicit closure is added; a raw split alone cannot pass.",
        "Derive inner profiles from actual source cross-sections, including front slit and return concavities. CeilingY.14/.10 are trial inputs, not validated heights.",
        "Keep upper-trouser continuation inside the coat lining with separately bounded caps; no coincident cap shortcut or bridge reattaching layers.",
        "Repeat exact parity, rest PBR/underside comparisons, affected-surface strain/collision and full motion/transition gates after a combined export.",
    ],
    "no_model_edited": True,
}
(OUT / "seam-proposal-v01-independent-review.json").write_text(json.dumps(record, indent=2)+"\n")
print(json.dumps({k: record[k] for k in ["status", "proposal_sha256", "closed_loop_count", "loop_vertices", "loop_length_m", "minimum_non_neighbor_segment_distance_m", "piece_inventory_before_closure", "currently_shared_accessor_rows_needing_layer_specific_handling"]}, indent=2))

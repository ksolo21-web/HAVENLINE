"""Independent, read-only topology and section evidence for the fused coat return."""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.collections import LineCollection

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = HERE / "structural_coat_review"
OUT.mkdir(exist_ok=True)
sys.path.insert(0, str(ROOT / "pipeline_tools/deps"))
from render_glb import GLB

source = ROOT / "source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb"
candidate = ROOT / "local_rig/character1-slender-rig-v05.glb"
sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(source) == "a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634"
assert sha(candidate) == "52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838"
model = GLB(candidate)
bind = np.load(ROOT / "local_rig/repaired_rig_v03_correctives/bind_mesh.npz")
mask = np.load(ROOT / "evidence/garment_fit/garment-mask-v01.npz")
p = bind["positions"].astype(np.float64)
tri = bind["triangles"]
mapping = bind["original_to_unique"]
assert np.array_equal(p[tri], model.pos[model.faces])
assert np.array_equal(bind["positions"], mask["positions"])
rgb = mask["sampled_rgb"]
edges, count = np.unique(np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), axis=1), axis=0, return_counts=True)
adj = coo_matrix((np.ones(len(edges)*2),
                  (np.r_[edges[:, 0], edges[:, 1]], np.r_[edges[:, 1], edges[:, 0]])),
                 shape=(len(p), len(p))).tocsr()
components, labels = connected_components(adj, directed=False)
band = (p[:, 1] > -.18) & (p[:, 1] < .13) & (np.abs(p[:, 0]) < .30) & (np.abs(p[:, 2]) < .25)
band_ids = np.flatnonzero(band)
band_components, band_labels = connected_components(adj[band_ids][:, band_ids], directed=False)
band_counts = np.bincount(band_labels)
band_edges = band[edges].all(axis=1)
representative = np.full(len(p), len(mapping), np.int64)
referenced = bind["referenced_original"]
np.minimum.at(representative, mapping[referenced], referenced)
prior = [[53291, 53652], [62842, 62488], [52858, 52859], [51971, 52348]]
witnesses = []
for rows in prior:
    w = mapping[rows]
    incident = np.flatnonzero(np.isin(tri, w).sum(axis=1) == 2)
    witnesses.append({"original_accessor_rows": rows, "welded_rows": w.tolist(),
                      "positions": p[w].tolist(), "sampled_rgb": rgb[w].tolist(),
                      "edge_length_m": float(np.linalg.norm(p[w[0]]-p[w[1]])),
                      "incident_v05_face_ids": incident.tolist(),
                      "one_connected_surface": bool(labels[w[0]] == labels[w[1]]),
                      "two_incident_faces": len(incident) == 2})

fig, axes = plt.subplots(2, 3, figsize=(14, 9), constrained_layout=True, sharex=True, sharey=True)
fig.suptitle("Actual rest surface: coat hem folds inward and joins the trousers", fontsize=16)
sections = []
tp = p[tri]
for ax, x in zip(axes.flat, [-.18, -.12, -.06, .06, .12, .18]):
    choose = np.flatnonzero((tp[:, :, 0].min(axis=1) < x) & (tp[:, :, 0].max(axis=1) > x)
                           & (tp[:, :, 1].max(axis=1) > -.18) & (tp[:, :, 1].min(axis=1) < .16))
    segments, colors, records = [], [], []
    for face in choose:
        t = tp[face]
        points, sampled = [], []
        for a, b in [(0, 1), (1, 2), (2, 0)]:
            da, db = t[a, 0]-x, t[b, 0]-x
            if da * db < 0:
                alpha = da/(da-db)
                q = t[a] + alpha*(t[b]-t[a])
                points.append(q)
                sampled.append(rgb[tri[face, a]] + alpha*(rgb[tri[face, b]]-rgb[tri[face, a]]))
        if len(points) != 2:
            continue
        points = np.asarray(points)
        if points[:, 1].max() < -.18 or points[:, 1].min() > .16:
            continue
        color = np.clip(np.mean(sampled, axis=0), 0, 1)
        segments.append(points[:, [2, 1]])
        colors.append(color)
        records.append({"v05_face_id": int(face), "segment_positions": points.tolist(), "rgb": color.tolist()})
    ax.add_collection(LineCollection(segments, colors=colors, linewidths=2.2))
    ax.set_title(f"X = {x:+.2f} m ({'right' if x < 0 else 'left'} side)")
    ax.set_xlim(-.215, .215)
    ax.set_ylim(-.18, .16)
    ax.set_aspect("equal")
    ax.grid(alpha=.15)
    ax.axhline(0, color="#aaaaaa", linewidth=.7)
    if ax in axes[:, 0]:
        ax.set_ylabel("Y: vertical (m)")
    if ax in axes[1, :]:
        ax.set_xlabel("Z: rear ←  → front (m)")
    sections.append({"plane_axis": "X", "plane_coordinate": x, "segments": records})
fig.savefig(OUT / "source_return_sagittal_sections.png", dpi=170)
plt.close(fig)
(OUT / "source_return_section_segments.json").write_text(json.dumps(sections, indent=2)+"\n")

record = {
    "original_source_sha256": sha(source), "frozen_v05_sha256": sha(candidate),
    "scope": "Original rest geometry outside hand repair. Exact actual triangle topology; no source, candidate, weights or geometry edited.",
    "welded_vertices": len(p), "triangles": len(tri), "whole_surface_connected_components": int(components),
    "whole_surface_boundary_edges": int((count == 1).sum()),
    "whole_surface_nonmanifold_edges": int((count > 2).sum()),
    "hem_band": {"definition": "Y in(-.18,.13), absX<.30, absZ<.25, vertex-induced adjacency",
                 "vertices": len(band_ids), "components": int(band_components),
                 "component_sizes": sorted(band_counts.tolist(), reverse=True),
                 "original_open_edges_with_both_endpoints_in_band": int((band_edges & (count == 1)).sum())},
    "physical_attachment_edges": witnesses,
    "interpretation": [
        "The source hem is not an independent open garment boundary: its return connects through two-sided manifold edges into trouser surface.",
        "A shared vertex has one posed position, so exact independent sliding across that attachment requires a topology split or deformation of the bridge.",
        "This geometric constraint and the tested repair failures do not prove no possible weighting or nonlinear corrective solution exists.",
        "Section plots show exact triangle-plane intersections with source texture colors. They are diagnostic cutaways, not modified assets or shaded appearance proof.",
    ],
    "validated_hidden_closed_cut_loop": None,
}
(OUT / "source_return_topology.json").write_text(json.dumps(record, indent=2)+"\n")
print(json.dumps({k: record[k] for k in ["whole_surface_connected_components", "whole_surface_boundary_edges", "hem_band", "physical_attachment_edges"]}, indent=2))

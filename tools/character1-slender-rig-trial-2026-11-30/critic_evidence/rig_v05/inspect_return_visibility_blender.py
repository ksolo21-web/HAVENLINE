"""Read-only conservative point visibility diagnostic; never opens/saves a Blender asset."""
from pathlib import Path
import json
import math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = HERE / "structural_coat_review"
OUT.mkdir(exist_ok=True)
bind = np.load(ROOT / "local_rig/repaired_rig_v03_correctives/bind_mesh.npz")
hidden_file = ROOT / "evidence/rig_v05/garment_builder_review/virtual_support/hidden_return_visibility.npz"
hidden_data = np.load(hidden_file)
p, tri = bind["positions"], bind["triangles"]
assert np.array_equal(p, hidden_data["positions"])
ids = np.flatnonzero(hidden_data["hidden"])
tree = BVHTree.FromPolygons(p.tolist(), tri.tolist(), all_triangles=True, epsilon=0.)
representative = np.full(len(p), len(bind["original_to_unique"]), np.int64)
referenced = bind["referenced_original"]
np.minimum.at(representative, bind["original_to_unique"][referenced], referenced)
views, visible = [], []
for elevation in [0., -35., -65., 25.]:
    for azimuth in np.arange(0., 360., 30.):
        a, e = math.radians(azimuth), math.radians(elevation)
        direction = np.array([math.sin(a)*math.cos(e), math.sin(e), math.cos(a)*math.cos(e)])
        seen = []
        for vertex in ids:
            start = p[vertex].astype(float) + direction * .00001
            point, normal, face, distance = tree.ray_cast(Vector(start.tolist()), Vector(direction.tolist()), 3.)
            if face is None:
                seen.append(int(vertex))
        views.append({"azimuth_degrees": float(azimuth), "elevation_degrees": elevation,
                      "visible_vertex_count": len(seen), "visible_welded_ids": seen})
        visible.extend(seen)
union = np.unique(visible).astype(np.int64)
record = {
    "source": str(hidden_file.relative_to(ROOT)),
    "input_directionally_hidden_vertex_count": len(ids),
    "tested_view_directions": len(views),
    "visible_from_at_least_one_tested_direction_count": len(union),
    "visible_original_accessor_rows": representative[union].tolist(),
    "visible_positions": p[union].tolist(),
    "views": views,
    "method": "Orthographic point-to-outside rays in48 directions:12 azimuths, elevations0/-35/-65/+25deg. Start10micrometres outward; ray through complete actual rest mesh,3m reach.",
    "limits": "Visibility of sampled surface vertices only. Conservative two-sided geometry; no backface rejection. This cannot certify visibility/invisibility of complete triangles, all directions, or posed surfaces. The original349-row radial-occlusion mask is not a surgery permission mask.",
    "release_approval": False,
}
(OUT / "radial_hidden_rows_multiview_visibility.json").write_text(json.dumps(record, indent=2)+"\n")
print(json.dumps({k: record[k] for k in ["input_directionally_hidden_vertex_count", "tested_view_directions", "visible_from_at_least_one_tested_direction_count"]}, indent=2), flush=True)

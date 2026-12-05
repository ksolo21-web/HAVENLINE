"""Write the observed material-by-material contract beside the cold-run receipts."""
import csv
import json
import sys
from pathlib import Path

log, dest = map(Path, sys.argv[1:])
lines = log.read_text().splitlines()
assert not any(line.startswith(("ERROR:", "SCRIPT ERROR:")) for line in lines)
rows = json.loads(next(line.removeprefix("PINE_AUDIT ") for line in lines if line.startswith("PINE_AUDIT ")))
assert len(rows) == 18
checks = ("uv_identity", "back_cull", "opaque", "all_levels_constant")
for row in rows:
    rejected = [name for name in checks if not row[name]]
    if row["format"] not in ("FORMAT_RGB8", "FORMAT_RGBA8"):
        rejected.append("normal channel format")
    if rejected:
        assert not row["normal_swap_and_depth_reuse"]
    row["exclusion"] = ", ".join(rejected) or ("other source material features" if not row["normal_swap_and_depth_reuse"] else "")
with (dest / "pine-materials.csv").open("w", newline="") as out:
    table = csv.DictWriter(out, fieldnames=rows[0].keys())
    table.writeheader()
    table.writerows(rows)
(dest / "other-passes.txt").write_text(
    "PineDepthPass and PineShadowPass use position-only indices from each listed surface, retaining all LOD triangles. "
    "They have no material UVs, alpha inputs or normal textures. "
    "Only SnowGround_NoPaintedPaths uses field_snow.gdshader and its inactive court blend. "
    "It uses world coordinates and default opaque back-face culling, with no normal atlas or mips.\n")

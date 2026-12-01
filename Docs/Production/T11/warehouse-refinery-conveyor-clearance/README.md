# Warehouse / conveyor compatibility: measure the existing refinery overlap

Runtime evidence following the source-only [equipment compatibility review](https://github.com/ksolo21-web/HAVENLINE/commit/56292de1bd51ec6d06eda2622a93cbf4d55baa83). Verified on PR #117 head 2d0dc4932bfaf3694cb1fc43d467539c094297b3, tracked game tree 98452ed03810338e1c18132a50ea97e09cb99bc2, Godot 4.7.2 ed1daf0bf. No claim about any newer equipment branch or target asset not in that tree.

A fully paid disposable camp routed all eight conveyor lanes. Five warehouse mouths were used on three faces. The right-side raw-meat outlet is separate; prepared-food in/out use the north face; planks and blocks share the west utility inlet, wood and stone the west utility outlet. The receipt records exact positions relative to the warehouse and the live routes using each mouth.

**Measured gap:** the existing plank and block cargo centerlines run through one 0.28 × 0.36 × 0.31 m refinery casing box immediately inside the western utility inlet. This is a model-space intersection, not a claim of a screenshot showing clipping or a blocked player path. The other five warehouse transfer centerlines did not intersect any refinery part in this layout. The external cooker-to-counter route is not a warehouse transfer and was not included in the local check.

For equipment integration, move or reroute the utility inlet's internal handoff around the refinery, with a sweep of the full plank and block mesh and a normal-camera run. Recheck door, player apron and emergency walking clearance independently. Keep raw meat distinct and preserve separate crude/fuel treatment and the unresolved recipe design. No visual asset, native file, recipe, PR, or equipment branch was changed.

Run `bash run.sh /path/to/HavenlineLevel1` after importing the exact engine. Four baseline assertions plus measured intersection details are in result.json.

# Mixed mineral cargo: failed bay unload and cold retry

Evidence-only, from native HavenlineLevel1 tree `98452ed03810338e1c18132a50ea97e09cb99bc2` at `461084002b78869c1d655f056ad278adc9cdf652`. Run `bash run.sh PATH_TO_IMPORTED_HAVENLINE_LEVEL1` with Godot 4.7.2; the harness uses a new disposable profile and three separate processes. Camp, storage upgrades, garage and truck are funded as prerequisites by the stock truck test helper. No cargo was injected: two native mineral nodes are deliberately placed in the drive corridor for this fixture; normal input drives through them, and native pines are also felled en route. This is not a route to an authored quarry, real Level 21, a new level-loader gate, or a refueling test.

- Drove a purchased snow truck out of its garage, broke both staged banks using the native blades, and parked with 8 metal, 7 slate, 6 wood. There was no earlier bank credit.
- Forced the actual unload write to fail by holding the native journal lock after committing the parked cargo. Verified the original journal hash, all cargo retained aboard, and zero bank credit for all three kinds.
- A fresh process reopened that exact journal, unloaded into the warehouse once, and saved 8 metal, 7 slate, 6 wood. A third process kept exactly those amounts with no repeated unload.

**Presentation failure:** The fault run still emits one `truck_unload` event before rollback, despite no durable credit. In `field_snow_truck.gd` at the parking dwell, `_commit()` queues a save through `field_opening.gd` and may return before durability; the scene still calls `_show_unload()` and requests the deposit cue. This proves premature publication and code path, not visible frame timing or subjective sound. A candidate repair should defer success presentation until the matching save acknowledgment and discard it on error, while preserving native bank conservation and retries. No production truck/save code was changed.

34/34 fixture assertions passed; the separately reported presentation failure is not a pass. No change to #117, #118, L11–50 rows or the T85 source.

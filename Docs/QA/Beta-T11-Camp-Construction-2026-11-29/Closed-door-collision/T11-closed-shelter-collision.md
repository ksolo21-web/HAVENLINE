# T11 reinforced shelter: closed-door collision witness

The reviewed reinforced model is art only: the native CharacterBody3D swept through the pictured closed door at center and 0.36 m to either side before the prototype was enabled. A static QA-only shell at the reviewed site stopped all three approaches after approximately 0.436 m of travel, while a short straight approach to the outer tread and a lateral bypass both remained clear. Removing the temporary collider restored the through-door result. This isolates the missing physical boundary without changing the model, site, gameplay runtime or paid fixture.

| Case | Art alone | QA closed shell |
| --- | --- | --- |
| Center / left / right sweeps toward closed leaf | 3 clear | 3 blocked by the named shelter hull |
| Exterior tread approach / lateral bypass | 2 clear | 2 clear |
| Center sweep after removing hull | clear | n/a |

Eleven new checks and sixteen inherited fixture/placement/frame/unchanged-journal checks passed (27/27). The same disposable paid camp and its eight paid service goals stayed intact. Site XZ (-3.5, 2.325), yaw 0°, hull 2.78 × 1.70 × 2.54 m, native player mask 1. The primitive box is **invisible physics geometry**, not player-visible art. Results use the actual player shape and Godot's collision query, not projected rectangles. Headless probes at selected points are not end-to-end touch walking or on-device performance.

[Machine evidence](collision-receipt.json) · [Prior closed-door view and provenance](../Reinforced-door-view/T11-reinforced-door-view.md)

## Reproduce and boundary

Use the exact imported paid QA setup described in the prior view (runtime commit `a820713324fc70e401fb847a8963197939395f2d`, Level 1 tree `c079c2cc300cb7396154d3540d63d38cab0314fc`), set `T11_REINFORCED_PROJECT`, `T11_PAID_FIXTURE`, `T11_STARTER_ASSET`, and `T11_REINFORCED_ASSET`, then run `bash run.sh`. Both assets and the copied fixture are digest-pinned by the parent QA. The runner only loads its marked disposable copy. The point sweeps do not establish tread height or foot contact, navigation ownership for workers or animals, open-door mechanics, all-angle shell fit, placement eligibility on other layouts, or persisted live build state. No live purchase, save migration, asset approval or integration is implied.

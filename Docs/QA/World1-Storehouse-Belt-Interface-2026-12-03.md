# Storehouse and conveyor interface handoff

[World-scale draft #147](https://github.com/ksolo21-web/HAVENLINE/pull/147) reports the exact approved-doorway trial breaking the Level 7 direct food lane and reducing a Level 10 fixture from 534 to 91 rail segments. The current #147 head retains the earlier house; it does not contain that doorway repair. This audit is source math, not an independent rerun of the reported merge trial.

[Doorway commit](https://github.com/ksolo21-web/HAVENLINE/commit/6941b62512e2a406efce877d1999c4ddd4659718) expands the planner's house footprint from 3.26 × 2.35 m to 5.0 × 4.5 m (enlarged half extents 2.50 m sideways and 2.25 m front/back) while preserving the old [conveyor mouth and approach offsets](https://github.com/ksolo21-web/HAVENLINE/blob/9f888a04dd2585903a420842ac3f52afb64ed0c6/HavenlineLevel1/field_conveyor_network.gd#L78-L124). [Planner obstacle construction](https://github.com/ksolo21-web/HAVENLINE/blob/9f888a04dd2585903a420842ac3f52afb64ed0c6/HavenlineLevel1/field_conveyor_network.gd#L169-L176) uses the changed warehouse footprint and adds clearance. This can affect a belt bypassing the house as well as belts ending at it.

| Connection | Existing outside approach distance from center on outbound axis | Compared to approved new outer face before planner padding |
|---|---:|---:|
| Rear meal intake | 1.898 m | 0.352 m inside |
| Rear meal dispatch | 2.498 m | 0.248 m outside |
| Left utility intake/dispatch | 2.106 m | 0.394 m inside |
| Right meat dispatch | 2.356 m | 0.144 m inside |

The player apron center is still at local Z +2.270 m, only 0.020 m beyond the new front face, compared with roughly 1.09 m beyond the old face. That is a geometry comparison, not evidence of an invalid player route through the open doorway.

Keep the accepted 2.12 m door clearance and building dimensions. Before any merge, check actual path clips/live receivers on the exact trial tree. Reconcile the interior-to-exterior port interface and wall penetration without silently dropping lanes, shrinking the house, moving frozen locations, or removing real collision. Demonstrate the Level 7 direct food delivery by source ID (not existing stock); compare Level 10's eight routes and 534 segments on identical fixtures; test the player and fully loaded survivor service path and cold reopen. No code, coordinates, workflow or pull requests changed.

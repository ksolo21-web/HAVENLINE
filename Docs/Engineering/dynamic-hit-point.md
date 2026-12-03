# Choosing a harvesting contact

The field worker asks for one contact on the live resource mesh when selecting a stance and again when beginning a swing. The stored point is in world metres. If no point is reachable, the worker can choose another stance or defer the source. The solver has no scene state. The worker still checks the travel segment for intervening obstacles. Payment, damage, cooldowns and resource yields use the existing gameplay path.

## Geometry and profile

`field_hit_point.gd` accepts the actor profile, feet, horizontal facing, target geometry and mining flag. Geometry contains a local `TriangleMesh` in `faces`, a local `AABB` in `bounds`, and its local-to-world `transform`. A valid result contains `ok`, world `point` and unit `normal`, height above the feet in `height`, horizontal distance in `depth` and an empty `reason`. An invalid result carries a reason and an infinite point.

| Profile field | Meaning |
|---|---|
| height | Standing character height in metres. All five requested character profiles use 1.90. |
| shoulder | Vertical rest shoulder height above the actor's feet. |
| arm | Rest upper arm plus forearm length in world metres. |
| hip | Standing pelvis height above the feet, used to estimate available shoulder drop. |
| tool_reach (optional) | Distance from the cutting point to the nearer grip on the held tool. The forester uses its own grip pair and shaft scale. |

`profile()` transforms UpperArm.R, Forearm.R, Hand.R (Palm.R on the forester) and Pelvis rest joints into world space. Without a bound arm chain, it uses 81%, 34% and 53% of standing height for shoulder height, arm reach and hip height, respectively. The matrix binds C1 hero (Character1CoatA190), companion reference (Character1Fresh), and Character2Compact, Character3Compact and Character4Compact independently at 1.90 m. In this base the actual companion also loads Character1CoatA190. No campaign character selection or asset binding changes are needed.

The solver intersects horizontal rays against real triangles, starting with the highest comfortable slice within the transformed bounds. It tries the centre line and two pairs of offset rays for irregular banks. It selects the nearest reachable intersection at the highest admitted slice, respecting the resource distance and facing gates, measured arm length, elbow bend, held tool lever and available shoulder drop. The finite low-target allowance applies below 0.45 m. Normals use the inverse transpose so nonuniform mesh scaling preserves direction. The fixed orbital tool length and visual scale are inputs (0.95 m and 0.50).

The forester and companion retain their timing and receive the solved point for the contact beat. The companion directs its shaft toward its own shoulders, keeps its untethered guard within arm reach, and follows through across rounded rock after contact. At the start of a turn the visible companion samples both sole heights and keeps the lower boot planted for the first step. The route keeps its heading, step duration and original 0.12 m correction cap. The lead's existing orbital contact uses geometry sweeps; the lead-rig test checks the solver envelope without moving or resizing the orbit.

## Verification

`tests/test_hit_point_solver.gd` constructs a known triangle surface and exercises actor scaling, low geometry, surface position, normal, repeatability and rejection. `tests/qa_hit_point_matrix.gd` uses the live trunk and bank triangles, adds a deliberately low, non-rendered triangulated stump and samples all five rigs, both tools, three headings and near/middle/far reachable stances. It first brackets the reachable interval inside the resource gates for each approach, requiring at least three admitted positions. It then independently measures the actual rendered edge/tip, both hand sockets, support boots, hips and triangle intersection on eight swing phases. `tests/qa_no_deep_squat.gd` also requires each rig to supply evidence in both height bands. The minimum standing-hip ratios are 0.85 for normal contacts and 0.70 for low contacts.

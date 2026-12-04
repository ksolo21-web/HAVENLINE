# World 1: camp connection to the kitchen aprons

Godot 4.7.2 headless, unmodified game at PR #147 head `174253bdda4bbb977cdd18313ce29e4163869ce9`, project tree `11f4d441c669203d9e76fec05b3b8f855ad0d01e`. Used the scale probe's seeded opening encounter, purchase sequence, and revealed-camp geometry in a disposable profile. The local test-only variant removed image capture and connected the existing camp flood-fill to each exact service entrance.

| Goal | Reachable from camp using swept 1.40 m capsule | Closest reachable grid sample | Final local approach error |
| --- | --- | ---: | ---: |
| Kitchen feed | Yes | 0.120 m | 0.220 m |
| Roast pickup | Yes | 0.130 m | 0.220 m |

The five existing camp destinations also passed. The local 0.62 m player capsule reached both exact service goals. No probe failures. Reproduce by running the hosted probe's normal camp staging in headless mode without image capture, then use its 0.26 m grid, seed and `capsule_sweep` unchanged. For each goal from `service_clearance`, set `entrance = goal + Vector3.BACK * 1.10`; require a sweep from a reachable grid point no more than 0.40 m away to that **exact** entrance, then retain the separate sweep from entrance to interaction range. This joins continuous collision-checked segments, not just the nearest grid distance. The result is for the staged camp state; it does not certify hands-on input, dynamic obstructions, the approved storehouse doorway variant, Level 7 meal-belt delivery, or phone performance. No gameplay, tolerance or workflow changes.

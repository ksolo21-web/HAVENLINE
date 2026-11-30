# T11 | Preserve the player when a returning save overlaps the shelter site

**Native restore witness; proposed mount policy only.** A future shelter load must not create a solid hull around an already restored player. Reconcile after native position restoration. With no verified ownership receipt, do not request a mount. With a valid ownership receipt and occupied ground, hold the mount while leaving normal controls and routes intact. As soon as the site is clear, request the mounting operations once, with no new charge. This witness simulates receipt validity with a boolean; it is not a live receipt adapter.

| Check | Result |
| --- | --- |
| Exact Level 1 source | `cec9ec89096b4e2bfb7494456f6b4a0c06da8980`, project tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`; all 979 tracked project file hashes verified |
| Test profile | Copy of the organically earned paid-and-rescued camp; no save editing or user save involved |
| First launch | Normal touch path into the future shelter, then native pause wrote (-3.70317, 2.82262), without a purchase |
| New launch | Exact saved location restored, within 1 mm of the recorded X/Z; no teleport, stock, journal, route or save byte change during repeated hold checks |
| Clear path | Player used ordinary touch to leave the site; mount requested exactly once in the probe, without charging or changing saved bytes |
| Verification | 11/11 checks on two independent Godot processes, with a byte-identical handoff |

The tested footprint is the prior reinforced closed hull, 2.78 × 2.54 m at (-3.50, 2.325). Neither launch installs a real hull or registers it with the path graphs. The safety requirement for production is to stage collision and both route registrations together after the verified receipt plus fresh occupancy check. If registration cannot complete, retain ownership and existing routes and retry safely; do not re-debit. Validate survivor, companion, enemy, and vehicle occupancy at the same handoff. Reentry before mounting, and restoration of existing obstacle/damage state, also need live integration tests. No performance, visual, or accessibility approval is conferred.

An initial harness compared the restore against the requested touch waypoint instead of the actual saved position and rejected the legitimate release coast. The checked-in probe compares against the persisted native value. Replay with `T11_LEVEL1_PROJECT=/path/to/exact/HavenlineLevel1 T11_EARNED_PROFILE=/path/to/marked-disposable-earned-seed bash run.sh`. The runner copies the primary file and separates its XDG directories; only the copy receives the pause write.

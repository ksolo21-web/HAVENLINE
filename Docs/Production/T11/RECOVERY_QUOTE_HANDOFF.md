# T11 recovery quote component (candidate; not wired to gameplay)

Engine base: [placement PR head 2d0dc493](https://github.com/ksolo21-web/HAVENLINE/tree/2d0dc4932bfaf3694cb1fc43d467539c094297b3). Superseding policy: [Compass d0515872](https://github.com/ksolo21-web/HAVENLINE/commit/d0515872ed6a13730dd75587ba605fa628c42b67) removes free repairs.

- Cooker, saw, drill and tower with positive HP and damage: keep tier and charge each current-price material at `ceil(0.35 × price × missing HP / max HP)`. One HP of damage is enough for a positive charge. A full-health item is not a repair.
- At zero HP, quote the exact Level 1 offer as a repurchase, not a repair. The player must deliberately authorize the repurchase.
- Gates and fences remain repairable even at zero. This slice does not replace the older positive perimeter bills with the general formula: an authoritative current price still needs binding. Furnace, tools and truck quotes remain outside this component.
- No shipping UI, game save schema, native ledger, or PR changes.

## Verification

Godot 4.7.2 ed1daf0bf. The revised 78-assertion component test checks every positive damaged cooker HP and the zero-HP repurchase boundary. The same test fails six assertions on the superseded free-threshold code.

The native save witness adds 42 assertions across two isolated profiles. A paid cooker at **26/28 HP** now requires **1 wood + 1 stone**; at **14/28 HP**, it still requires **3 wood + 2 stone**. Insufficient stock and stale quotes do not mutate the live copy; a competing lock leaves original journal bytes intact; a retry saves exactly one charge and restored HP. Each run reopens in a new Godot process and retains the original build receipt. This uses the unchanged field inventory and save writer but invokes the detached candidate, not the gameplay repair button.

From the folder containing the new witness, run `bash run.sh /absolute/path/to/imported/HavenlineLevel1`.

## Integration contract

Bind authoritative current-tier and Level 1 prices, revalidate locality, occupancy and funds at commit time, and preserve the native pause/save/flight guards. Publish debit and condition atomically before restoring collision or reporting success. Do not reuse the original build receipt for a replacement. Worker repair must not auto-rebuy. The last fence cargo witness stays valid for admission and persistence, not for selecting an approved perimeter price.

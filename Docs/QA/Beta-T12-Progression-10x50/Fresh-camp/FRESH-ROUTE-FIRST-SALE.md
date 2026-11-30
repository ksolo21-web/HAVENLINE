# T12: genuine camp-to-first-sale route, one durable coin

**20/20 continuation checks and 1/1 cold-reopen check passed.** This extends the
[hearth](FRESH-CAMP-WITNESS.md) and [first storehouse](STORE-AND-COOKER-DIAGNOSIS.md)
witnesses on disposable profiles through the first live sale. All route stages used
touch/drag steering and ordinary game physics, with no hand-authored inventory, save,
or actor placement. The continuation starts from a copy of the genuinely earned
starter storehouse save. It adds the
[isolated cooker patch](https://github.com/ksolo21-web/HAVENLINE/blob/a95ce40897dd77178a86a38db858e83d44239866/Docs/QA/Beta-T12-Progression-10x50/Cooker-guard/player-cooker-intake.patch)
to the same pinned prospective source; it does not modify the live game or Codex's branch.

The character used the south gate, gathered stone at the quarry and wood at the pine,
paid for both storehouse upgrades in order, expanded east, and paid for the cooker
using native receipts. Feeding, collecting and walking to the counter were ordinary
interactions. At capture, the cooker had produced three meals from gathered meat;
one was sold and the player picked up one coin. The next process restored one sold
meal, one pocket coin and an empty till, with the exact paid order intact. The cooker
guard's spare-raw protection is independently covered by the controlled tests; this
normal route had no carried raw left at the output capture. Banking was not tested.

This particular route used no paid survivor, hired worker, conveyor or vehicle.
It proves a working direct player route, not that every proposed World 1 objective
or the optional survivor-and-delivery branch is implemented. Route segments consumed
roughly 142 simulated seconds in this scripted headless witness, excluding reloads;
this is **not** representative phone performance or human pacing. The relevant
native receipts total 84 wood, 30 stone and five meat bundles in construction
spend, plus actual cooker inputs. The earlier 92-wood lower bound includes a separate
eight-wood rescue purchase, not present in this run.

## Reproduce

Run the earliest two probes on the pinned unmodified project with isolated profiles.
Copy the paid storehouse profile to a new guarded temp directory. Apply the cooker
review patch to a separate copy of the same project; import under Godot 4.7.2. Pass
the disposable profile marker with `--l1-disposable-profile=...` and use
`fresh_store_to_sale.gd` as the scene runner, then restart with `--sale-reopen`.
Use a separate XDG data/config/cache. [Receipt](fresh-sale-evidence.json).

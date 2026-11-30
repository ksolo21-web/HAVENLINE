# T12: expansion, first wood storage, and cooker handoff

Exact unmodified prospective source `cec9ec89096b4e2bfb7494456f6b4a0c06da8980`; same
979-file verification as the hearth witness. No shipping code, save schema, or campaign prices
changed. Actual game physics ran headless with the test supplying ordinary touch/drag events.

## Real inputs on the earned save

Continued on a disposable copy of the genuinely earned hearth save from the linked
[hearth witness](FRESH-CAMP-WITNESS.md). Departed through the south gate, mined six stone
from the starter quarry, gathered the needed wood from the pine, and returned through
the gate. The actual first-expansion plot accepted 12 wood and 6 stone. The starter
storehouse accepted 10 wood after expansion. After leaving and re-entering the apron,
the first loose wood bundle landed in storage. **13/13 route assertions passed** in the
second attempt (31.25 simulation seconds), and **2/2 cold-restore checks** passed:
paid order and tier intact, first wood receipt restored. The writer observed the first
landing with one wood stored; more automatic packets landed before exit, and the cold
reader saw three wood and two meat stored. The first attempt targeted
a waypoint too close to the gate, failing to reach that point; direct movement through
the opening worked. Not a general issue verdict or mobile performance timing.

## Staged cooker failure isolated, no lost raw unit

The published existing completion fixture failed its combined assertion after roast pickup.
Repeating its exact phases with observation-only instrumentation (same runtime, fresh staged
profile authored via exact old v3 writer; **not** the natural route above) showed:

| Field | Before visiting output apron | After collecting roast |
|---|---:|---:|
| Held cooked meals, live and saved | 0 | 1 |
| Carried raw meat, live and saved | 1 | 0 |
| Cooker hopper raw meat | 0 | 1 |
| Served orders | 0 | 0 |

The extra raw unit was not destroyed or counted as a sale. It moved into the cooker hopper
on the same visit. The actual input offer uses proximity to the cooker wall rather than
just the designated feed side; the [worksite selector](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_worksites.gd#L48-L104)
allows a raw handoff while the player occupies the [output apron](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_lakeshore.gd#L7-L13).
Cross-check natural movement to the output with one extra raw bundle; compare with the input
side and with automatic handoff off. Do not change the acceptance fixture to bless a side
effect. Decide whether output-only pickup is intended (recommended) and preserve deliberate
feeding and machine throughput. The natural camp-to-first-sale route is still open.

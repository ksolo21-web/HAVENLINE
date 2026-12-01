# T11: Player and survivor compete for the same gate repair

Evidence only. Native HavenlineLevel1 source commit `461084002b78869c1d655f056ad278adc9cdf652`, tree `98452ed03810338e1c18132a50ea97e09cb99bc2`; no runtime edits, balance changes, release approval, or claim about Android performance.

## Reproduce

With that project's Godot assets already imported, run `bash run.sh /path/to/HavenlineLevel1` using Godot 4.7.2. The runner makes a new disposable profile for each of the four cases. It launches a separate process to verify the exact checkpoint after each attempted repair. The probe funds the actual survivor and lets its repair planner reserve stock; it positions both actors at the service point to isolate same-frame admission from routefinding. An actual raid damage call breaches the built south gate. The probe exercises both orderings of the two real repair entry points with unequal stock, with and without a valid native save lock.

## Expected handoff

- On an ordinary save, only the first actor should pay the legacy quote (7 wood, 3 stone); the other actor should keep all stock. Cold restart must show one repaired gate and one debit.
- On save rejection, neither actor should pay. In addition to restoring both stocks, the live gate must remain breached and the repair success event must not fire.
- The regression probe requires the first condition and the stock/disk parts of the second. The report records the live state and event in the fault case as observations, not a passing rollback gate.

The four cases isolate contention and stock ownership. They do not validate automatic survivor routing, the T85 economy formula, or the behavior of two different repairs. See `probe.log` for full check results.

## Result

46/46 scoped assertions across eight Godot launches. Both ordinary orders charged exactly one actor and reopened repaired. With the native save lock, neither player nor survivor was charged, but either first actor produced one success event and the live director still treated the gate as repaired; a fresh process reopened it breached. This reproduces the visible rollback defect for the survivor path as well as the player path and rules out a double debit for this same-frame test.

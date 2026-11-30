# T11 conveyor drain: app-pause and cold-reopen recovery

**15/15 checks passed** across a writer and a separate cold process. This is an isolated test of the [remodel-drain patch](../Shelter-remodel-drain/T11-SHELTER-REMODEL-DRAIN.md), not a shipping shelter or a physical Android pause/fold test. The held layout was never mounted or charged.

The native project is pinned to `cec9ec89096b4e2bfb7494456f6b4a0c06da8980` (Level 1 tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`), with the existing optional footprint patch and isolated remodel drain patch. Godot 4.7.2 headless, 60 simulation ticks per second. The all-eight paid lane fixture is a disposable copy (`dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e`).

- The test deposits one wood and one meat via the native balance and receipt methods. Both enter actual native transit. The hold starts against the installed route signature; a second wood and meat stay at the warehouse.
- The native application-pause notification releases the ephemeral hold, keeps routes and positions in place, and writes both native transfer cursors and both queued warehouse balances. At checkpoint the first wood load was 18.01% along its path and the meat 15.96%. Neither had landed. The hold itself is not a saved field.
- The fresh process read the identical save digest (`8e769e61…`). Both loads were visible within 1mm of their saved positions, both shelf tokens remained, no old hold resumed, and no unpurchased shelter appeared.
- The two restored loads arrived without a fresh dispatch. Each waiting shelf token then dispatched once and arrived once. A further 125 physics ticks generated no duplicate raw-lane credit. Counts are matched by native source/destination position for each lane so other finished-product freight is not miscounted.

[Raw result](results.jsonl) · [Harness](traffic.gd) · [Runner](run.sh). Native lifecycle notification was invoked in the test; engine termination before the pause checkpoint, operating-system lifecycle behavior, visual cues, ready-state occupancy revalidation and the real purchase transaction remain separate checks.

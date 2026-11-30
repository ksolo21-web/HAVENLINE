# T12 | Recover a survivor's delivery from an older camp

A true older Level 2 preview could keep its progress while its survivor remained stuck on a delivery. This test resumed the organically earned profile originally saved by `dcad2f2201af34af1fe64dd2f35160c601e1cb81` (v6) and forwarded using the native v14 writer. It contained one wood already assigned to the porter, 20 on the shelf, 41 carried by the player, and no owned saw.

**Baseline:** On exact Level 1 source `cec9ec89096b4e2bfb7494456f6b4a0c06da8980` (tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`), the porter walked to the unbuilt saw. The plot's position is finite, but the station recognizer correctly refuses it until the saw has been bought. The porter then alternated travel and unload states (554 observed phase entries over 720 physics ticks) without crediting the wood or finishing that job. This is a gameplay stall, not a load failure.

**Candidate:** If the destination is not owned, use the existing return-to-shelf path, as already done for a newly active feeder belt. No price, offer, new save field, or credit is synthesized. The returned unit goes into the same stock bay in the normal committed deposit.

| Exact runtime witness | Result |
| --- | --- |
| Old migrated profile + candidate, actual job and cold reopen | 7/7 checks. One deposit moved the shelf from 20 to 21; the pending delivery cleared. The next process read the exact new save and did not deposit again. The player kept 41 wood, Level 2, eight purchases, and one banked coin; no free saw or hopper credit. |
| Newer profile with purchased saw and no feeder belt, before and after candidate | 4/4 each. The harness selected the job via the native controller and let normal movement/transfer run. Shelf 8 → 7, saw hopper 0 → 1; no return deposit, both builds. This is not an autonomous job-selection pass. |
| Exploratory newer-profile idle observation | No autonomous wood dispatch by 3,600 fixed physics ticks in the candidate. Other work did occur. Job prioritization is unverified here and was not changed. |

Verified all 979 tracked input files; only `field_survivor.gd` differs in the exact test overlay. [Patch](return-unowned-supply.patch) is stored with the evidence, not applied to Codex, main, or a released build. Replay using the matching exact project path and a marked disposable profile; run `bash run.sh` with `T12_LEVEL1_PROJECT` and `T12_EARNED_PROFILE` set. Run `bash run.sh --owned-control` with the separately earned paid-saw seed for the control. No edits to the source profile; the runner copies it before boot. Legacy v14 seed SHA is `53f5aa77e8430981377b0dfbae652fa7138b3ffe095c57710b0e2c28bc21f277`. Paid-saw seed SHA is `305b823e3a86d53628301a2261e663e030b22dbc22b2bed38991e1e56a5ff226`. Separate verification still needed for interrupted save during return, multi-bundle cargo, and other resource types. This is not the World 1 campaign implementation or a release decision.

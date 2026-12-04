# World 1 rubber: attended time replay

Independent diagnostic replay of [draft #149 at 17a6c249](https://github.com/ksolo21-web/HAVENLINE/blob/17a6c249e8bece6740497158b782d56e4040acf8/Docs/Design/T85-rubber-chain-options.md). Design simulator only, not an engine playtest. No progression, bill, gameplay or published-simulator edits.

| Extra attended seconds per rubber | Runs | L31–40 substitution | Tap raids | Largest typical step | Verdict |
|---|---:|---:|---|---|---|
| 0 (baseline) | 200 | None | Baseline rules | +11.4% at L31 | PASS |
| 0.75 | 20 | 50% of rubber to fuel | On | +11.9% at L31 | PASS |
| **1.75** | **20** | **50% of rubber to fuel** | **On** | **+12.3% at L31** | **FAIL S1** |
| 5 | 200 | 50% of rubber to fuel | On | +28.0% at L30 | FAIL S1 |
| 6 | 20 | 50% of rubber to fuel | On | +27.5% at L30 | FAIL S1 |

The 1.75 s scenario budgets the draft's ~1 s per bundle for collecting a set of full buckets plus 0.75 s per bundle of hands-on rack interaction, before any uncounted extra handling. It is an explicitly selected sensitivity case, not measured gameplay. It also dips by 6.6 minutes at L49, missing that level's drop allowance by ~0.5 minutes. The 200-run 5 s case independently matches Compass's published 28.0% increase. All replays here use seed 8501; the thin passing case is not a robustness claim.

The simulator adds `extra_s * rubber_count` to existing handling; it does not implement bucket readiness, rack queues or player interactions. For the partially attended proposal, reconcile AT-5 with loaded racks continuing while the player walks away **in-session** and pausing offline; treat the staged load/turn and resin collection as separate active costs. Time the batch route with all 24 truck rubber, and test rack contention and tap destruction/recovery separately. The 200-run tap-raids scenario logged 138,903 tap hits and no broken set, so it does not exercise the all-taps-broken recovery case.

## Reproduce

Use the pinned #149 source in a disposable checkout. Run `python3 sim/rubber_chain/rubber_chain_overlay.py --extra 1.75 --share 0.5 --tap-raids --runs 20 --seed 8501`. The failing exit code is 1, with `RESULT: FAIL`. Use the parameters in the table for the other cases, removing `--tap-raids` and using `--share 0` for the baseline. Review the pinned design branch separately; no implementation approval is inferred.

# Camp Move: time the native save worker

Evidence only; no production save changes. Start from the disposable game overlay and lifecycle timestamps in ae559a49711a3eb413469bdd4c82c1dd4dceb40d. Apply `timestamps.patch` inside that overlay only (`patch -p0`). Use the previous receipt fixture run.sh and probe.gd; run three times with no flags, with `--heavy`, and with `--heavy --fault`, giving each process fresh disposable save state. Recorded desktop Godot 4.7.2 logs and parsed results here. Instrumentation includes all native commits in the logs; the last worker block before POSITIONS is the tested Camp Move, after the fixture made prior writes.

| Fixture | Total receipt IDs | First restore | Claim lock | Primary check | Second restore | Snapshot + encode + digest | Stage write + verification + rename | Whole pause |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| light | 4119 | 3.8 | 0.0 | 0.6 | 3.8 | 2.7 | 2.4 | 18.8 |
| heavy | 60119 | 41.8 | 0.0 | 0.4 | 73.6 | 126.9 | 29.2 | 321.4 |
| locked | 60119 | 36.9 | 0.1 | not run | not run | not run | not run | 81.0 |

Times are medians in milliseconds (three runs per row), not percentiles or Android measurements. The two restore intervals are configuration+validation, and the second also includes capturing the first copy's snapshot. Median per-run combined restore cost for heavy writable saves was 115.4 ms. The encoding bucket starts with the validated copy's snapshot and includes any receipt comparison/cache work, string assembly and digest; these are not independently measured, so this does not prove full re-encoding or that the per-kind count dominates restore. Stage timing starts after encoding and digest; the lock rejection never reaches either encoding or stage. The first restore still ran when the lock was held.

165/165 checks passed across all runs and fresh-process reopen controls. The locked saves preserved the original model, route, stock and journal, while successful saves moved once and reopened at the new position. Next isolate cache comparison vs actual stringify and the restore receipt scans. Do not remove validation, publish a position before persistence, or bypass stage verification.

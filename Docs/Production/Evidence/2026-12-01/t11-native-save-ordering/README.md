# Native save ordering: current session diverges from cold reopen

Native Level1 tree `98452ed03810338e1c18132a50ea97e09cb99bc2` at `461084002b78869c1d655f056ad278adc9cdf652`, also verified against PR #117's tracked game. Godot 4.7.2. Run `bash run.sh IMPORTED_HAVENLINE_LEVEL1` and then `bash run.sh IMPORTED_HAVENLINE_LEVEL1 --poll`. Separate disposable profile per case, separate Godot processes for write and reopen. Prerequisite camp and two wood collections are staged; the deposits, scheduler, pause handler, inventory validation, real competing-lock rejection and journal writes are native. The harness controls which worker call sees the lock and when the poll is eligible to replay the ordering deterministically; this does not estimate frequency on mobile.

| Controlled order | Store outcomes | Current session | Fresh process |
| --- | --- | --- | --- |
| Application pause finishes A, then flushes dirty B | A (1 wood) commits; B (2 wood) rejected | Error shown, rolls back to 0, last_good still 0 | 1 wood, only A's token |
| Ordinary poll discovers failed A while dirty B is eligible | A rejected; that very poll already queued B, which commits after the lock is released | Error shown, inventory rolled back to 0; late outcome changes last_good to 2 | 2 wood, both tokens |

19 fixture assertions passed; the disagreement is a confirmed defect in both cases, not a pass. Failed writes did not overwrite the journal; case two used a distinct successor write that should not have started before recovery. The findings complement, but do not on their own fix, gate and truck presentation issues.

Proposed review gates: (1) make a successful result preceding a later flush error available explicitly, so rollback targets the newest acknowledged local snapshot, not an unopened external writer's state; (2) consume/branch on a failed poll result before any new capture or worker launch; (3) keep the competing-writer revision check, stage verification, and one retry, then rerun pause, truck, gate, and transfer controls. Baseline did not change any protected file, workflow, PR or data.

# Campaign pad: late save refusal reproduced in Godot

Exact source: [#137 at b3a9aaa8](https://github.com/ksolo21-web/HAVENLINE/commit/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2). The earlier [source-path prediction](../World1-Campaign-Pad-Rollback-Visibility-2026-12-03.md) now has a deterministic **Godot 4.7.2 component reproduction, 10/10 observations**.

`python3 reproduce.py` runs the exact captured `_save_outcome`, `_refresh_field`, `_present_paid_project` and `set_due` bodies with disposable replacements for the outer game, ledger, renderer helper and art asset. The scene uses actual Node3D visibility. The simulated final wood and `ERR_BUSY` drive the real method order: present a paid stack, then receive a refusal. No real save or game data is opened.

| Control | Observed |
|---|---|
| Unpaid | One wood due; pad and price visible |
| Pending payment | One completed stack added; original pad and price hidden |
| Delayed refusal | One wood returned, paid receipt undone, saving paused, transfers cancelled |
| Same scene after refusal | **Finished stack still visible; original face and price still hidden** |
| Fresh reconstruction | Pad and price visible; no stack |
| Accepted write | One completed stack; no rollback |

A passing reproduction means the defect was consistently observed. This does not yet prove its incidence in a full native run or the sound/caption behavior. Retest on an earned L2 route with the ordinary asynchronous writer and both a refused/accepted final payment. Preserve the safety pause. No production fixes were made.

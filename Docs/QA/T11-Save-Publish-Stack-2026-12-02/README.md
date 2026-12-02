# T11: exercise both save-publication guards together

On #117's proposed merge `5b05f3c58eff08c098fa0849c4b7849f1d84fb24`, the first revision reader can return while a new save is still publishing. This repeats the independent #128 regression on the current T11 target, not on #128's own branch. The runner and its marked disposable profile helper match their Git blobs from #128 `ca0450d0856d3dfa2e556ce62030aa63d24e29e8`. All unmodified GDScript runtime dependencies match the proposed merge's Git blobs. Scoped headless Save/Inventory/Progression components only; no game scene or phone.

| Scratch build | Launches passed | Observed |
| --- | ---: | --- |
| Local profile guard only (prior #127 overlap witness) | 0/3 | Missed the outside replacement at first publication in all three launches. |
| Reader lock change only (#128 logic) | 0/3 | Detected first replacement but failed 14, 7, and 5 worker-state assertions on disposable profiles. |
| Both guards | 3/3 | Detected first and subsequent outside revisions and completed 900 scheduled stress iterations across three launches without a failed assertion. |

Preserve both checks when integrating: the new observer lock does not substitute for separate profile-validation state. This does not establish that native production saves suffer the disposable-profile issue. No PR, game source or workflow updated. Exact launch output and Git blob identifiers for the three tested variants are in results.txt.

To reproduce, stage exact merge Save/Inventory/progression dependencies in an isolated Godot project; use #128's `qa_field_save_threads.gd` and `lifecycle_test_profile.gd`. Apply the one-line local profile change shown in the prior guard-overlap evidence and the #128 observer change independently. Run each variant with distinct XDG directories and Godot 4.7.2, using the exact #128 runner.

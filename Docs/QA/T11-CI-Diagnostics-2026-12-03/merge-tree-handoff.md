# T11 exact proposed-merge verification checklist

Six source checks on December 3, 2026. The [clean branch artifact](hosted-artifact-audit.md) used `2d0dc4932bfaf3694cb1fc43d467539c094297b3`. GitHub currently computes proposed merge `5b05f3c58eff08c098fa0849c4b7849f1d84fb24` with zero hosted checks on that SHA. [Exact branch-to-merge compare](https://github.com/ksolo21-web/HAVENLINE/compare/2d0dc4932bfaf3694cb1fc43d467539c094297b3...5b05f3c58eff08c098fa0849c4b7849f1d84fb24) has four changed paths:

| Runtime file | Effect | Required combined-build check |
| --- | --- | --- |
| `HavenlineLevel1/field_save.gd` | Worker publishes the journal and updates its checksum under a shared mutex. | Hold the writer right after atomic rename; a same-process payment or move overlapping publication must not be classified as a foreign write. A genuine foreign write must still be rejected. Cold reopen must show one receipt, latest accepted position, and unchanged resource accounting. |
| `HavenlineLevel1/field_world_map.gd` | Map legend width and minimum-size cache are reset before placement. | Open Map at cover and inner widths; check first-open and reopen wrapping. In the same run, confirm Camp Move wins over the old Map hitbox, and Map opens normally again after leaving Camp Move. |

Two additional files are historical regression scripts in `Playtests/T10-Feedback/Playground-0.10.8/tests/`, not active project suites. They document coverage for the publish race and legend layout but are not themselves proof against this merge. Run the existing placement/control/raid/motion/gate set against the exact proposed merge plus the two focused checks above. Keep branch and merge receipts distinct; await formal reviews after validation. No workflow, source or PR edits.

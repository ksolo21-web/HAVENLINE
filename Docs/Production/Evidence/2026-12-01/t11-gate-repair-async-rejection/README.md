# T11: south gate repair disagrees with its save after a rejected write

This is a reproducible defect on PR #117 head `2d0dc4932bfaf3694cb1fc43d467539c094297b3` and native tracked Level 1 tree `98452ed03810338e1c18132a50ea97e09cb99bc2`. Unlike the earlier synchronous evidence, field and carry ticks are enabled at the moment of repair, so the native handler queues a save rather than waiting for it. Prerequisites, funds and player position are staged, and the gate is breached by the real raid damage call. The fixture invokes the native player repair action directly, not the repair button. Run `bash run.sh IMPORTED_HAVENLINE_LEVEL1` and `bash run.sh IMPORTED_HAVENLINE_LEVEL1 --fault` with Godot 4.7.2 and dedicated disposable profiles.

| Case | In current session after save outcome | New Godot process |
| --- | --- | --- |
| Writable journal | Gate repaired, both leaf colliders active, 7 wood + 3 stone spent once | Same condition and payment |
| Journal lock rejection | Stock returned and journal unchanged, but gate stays repaired, colliders active and raid spend remains recorded in memory. One repair-success game event was already emitted. | Gate breached, colliders disabled, stock restored, zero durable repair spend |

Both cases mark the gate repaired before the journal changes. In the locked case the failure is flushed explicitly through the real scheduler and the live condition is sampled again after 25 ticks; it is still wrong. The initial native synchronous failure handler cannot restore the gate since it only checks `persist_blocked` when requesting the checkpoint. The later native save outcome restores inventory but not the separate raid director and active leaf state. The replay logs pass 14 checks establishing controls and ledger behavior; the live-vs-cold divergence is a demonstrated defect, not a pass.

Acceptance for an integrated fix: preserve the breached condition and present pending feedback until the matching durable acknowledgement (or restore both condition and colliders on failure), never emit a success cue before durable completion, admit one deliberate retry, keep occupancy checks and exact stock across two cold starts. No repair price approval or production file edits in this commit.

# T12/T17: A customer sale rejected by the save journal leaves stale transfer state

Evidence only on the exact PR #117 game tree `98452ed03810338e1c18132a50ea97e09cb99bc2` (`2d0dc4932bfaf3694cb1fc43d467539c094297b3`). This is the buyer-to-counter sale, not player/worker collection of already-paid cash. No runtime files were edited.

Run `bash run.sh /path/to/imported/HavenlineLevel1` under Godot 4.7.2. The probe stages one legitimately backed meal and one frozen order; the actual counter admits a visitor, walks it to the front, initiates its payment and animates the exchange. Four separate Godot launches cover a journal lock, cold reopen, a clean sale retry and a second reopen.

In the locked run, the meal, counter cash, earned cash and served count roll back exactly, and the save bytes do not change. But the sale already emitted the counter-trade signal and the counter still reports the cash in flight. The native game loop freezes the stale presentation when progress is paused; the guest does **not** walk off in normal play. A diagnostic component-only continuation confirms the unpaid presentation was not canceled because, if advanced separately, the guest is handed the meal model and triggers departure with no ledger sale.

On a clean restart the initial order can be retried, and only the successful instance persists one meal sold and one cash on the counter. A following restart does not replay the sale or duplicate the cash.

Acceptance: publish the sale cue and handoff state on durable acknowledgement (or fully cancel and restore visuals on rejection). Verify exact stock and receipt conservation on retry. This test checks gameplay state/signals, not audible cues or visual quality.

All 16 scoped assertions passed across four launches; stale transfer state is the observed defect, not a passing release gate.

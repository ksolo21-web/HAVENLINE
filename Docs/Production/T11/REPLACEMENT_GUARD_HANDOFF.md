# T11 replacement confirmation guard (staging)

Placement base: PR #117, `2d0dc4932bfaf3694cb1fc43d467539c094297b3`. This slice is not wired to the game; it adds no workflow, save schema, protected engine edit, or live price.

Native recovery baseline demonstrates that a destroyed machine can currently be repaired rather than rebought. The confirmation guard separately proves that a delayed "Rebuy" for the first wreck cannot authorize a second wreck of the same site, at the same world level and price. The guard returns an intent for a Level 1 replacement. It neither changes resources nor promises a durable save. Gates and fences never get replacement intents.

## Native integration obligations (not implemented here)

- Bind offer/confirm to the active saved world and clear captured intents on world reload/switch. Use the stable site ID and a monotonic per-site destruction epoch that increments once on the actual alive-to-destroyed transition, not on each damage tick/load. Persist the epoch and the latest replacement receipt. A fresh genuine wreck must not reuse the previous epoch.
- Recompute the current Level 1 bill from the approved live catalogue. Use the same available resource pool as native debit, net of reservations. Normalize persisted integer fields in the native adapter with safe range checks; never coerce untrusted confirmation payloads.
- In one native commit, recheck the same site, epoch, state, canonical bill, receipt and available stock. Commit exactly one debit, a replacement receipt separate from the original paid build/upgrade receipts, and the Tier 1 restored state. Report success only when durable. Failed writes must not consume the intent, or leave a visible replacement or debit. This pure guard is not a second transaction ledger.
- Run real raid destruction/rebuild, insufficient funds, hold-to-release/cancel, repeated confirmation, a write-failure retry and cold reopen; repeat through a second loss and confirm the old intent does nothing. Retain supported returning saves. Verify controls, accessibility/audio and normal-camera presentation in runtime separately.

## Reproduction

Run `godot --headless --path HavenlineLevel1 --script tests/qa_t11_basic_replacement_guard.gd`.
The 28 assertions use supplied state snapshots, not a real save or gameplay session.

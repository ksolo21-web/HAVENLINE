# Campaign work order: same-level save rollback visibility

Exact [draft #137](https://github.com/ksolo21-web/HAVENLINE/pull/137) head `f2933d2714289b66861fb923162bdca70ba0a6d3`. **8/8 source checks**, not a native capture. The newer ledger/transfer candidate still needs an earned Level 2 tender test.

1. A [landed payment](https://github.com/ksolo21-web/HAVENLINE/blob/f2933d2714289b66861fb923162bdca70ba0a6d3/HavenlineLevel1/field_carry.gd#L705) emits inventory change, landed and purchase completion. [Inventory change](https://github.com/ksolo21-web/HAVENLINE/blob/f2933d2714289b66861fb923162bdca70ba0a6d3/HavenlineLevel1/field_opening.gd#L1139) queues the write and immediately refreshes in normal physics. Disabling physics can hide this ordering by flushing inline.
2. [Refresh](https://github.com/ksolo21-web/HAVENLINE/blob/f2933d2714289b66861fb923162bdca70ba0a6d3/HavenlineLevel1/field_opening.gd#L1395) invokes [paid presentation](https://github.com/ksolo21-web/HAVENLINE/blob/f2933d2714289b66861fb923162bdca70ba0a6d3/HavenlineLevel1/field_opening.gd#L1590) on the temporary receipt. For `L2_project_1` it attaches a log stack and hides the original pad children. [Purchase and reveal cues](https://github.com/ksolo21-web/HAVENLINE/blob/f2933d2714289b66861fb923162bdca70ba0a6d3/HavenlineLevel1/field_opening.gd#L1210) also precede the asynchronous acknowledgement.
3. On [save refusal](https://github.com/ksolo21-web/HAVENLINE/blob/f2933d2714289b66861fb923162bdca70ba0a6d3/HavenlineLevel1/field_opening.gd#L1174), the ledger is restored, but the same-level refresh does not rebuild the pad or clear the paid art. [Set due](https://github.com/ksolo21-web/HAVENLINE/blob/f2933d2714289b66861fb923162bdca70ba0a6d3/HavenlineLevel1/field_offer_floor.gd#L94) only toggles the parent and updates the meter. The predicted result is a finished stack on an unpaid pad until scene reconstruction. A correct cold reload alone would not catch this disagreement.

## Native test

Use an earned Level 2 save. Pay all but one unit normally and cold-reopen. Pay the final unit with physics enabled and force the save worker to refuse the write after presentation (not an earlier revision rejection). Capture pending/refused/reopened balances, remaining amounts, piece/pad visibility and purchase/audio events. After refusal: the unit is returned, there is no receipt or finished stack, the original unpaid pad is restored, and there is no durable success cue. Preserve the safety pause. One retry after restart should debit once, add one log stack and emit one completion. Add a matching accepted-write control. No runtime/price/layout modifications.

## Source checks executed

- Payment emits inventory change, landing and completion in order
- Normal physics requests a later save and refreshes immediately
- Refresh presents the paid project
- Paid art hides the original pad children
- Rollback refreshes with no forced pad rebuild
- Same-level refresh leaves the paid presentation cache
- The reopened parent does not restore hidden children
- Purchase cue does not wait for durable acknowledgement

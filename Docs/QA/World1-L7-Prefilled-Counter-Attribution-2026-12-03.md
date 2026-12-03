# Level 7: distinguish direct-belt arrival from prefilled sales

Source: [draft #137](https://github.com/ksolo21-web/HAVENLINE/pull/137) at `b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2`. The PR body now reports that a fresh-chain diagnostic exposed a prefilled counter edge case. **Nine source/logic checks** below, not another game run.

The [committed L7 start](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/tests/fixtures/w1_l07_start_v18.json#L1) has **7 portions already on the counter**, **no direct/stored reservations in flight**, **0 completed portions on the shelf**, and 21 portions already sold. The conveyor receiver holds [8](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/field_conveyor_receiver.gd#L8). The [first frozen L7 order](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/levels/data/w1_l07.json#L35) needs 2. The same fixtures must not be regenerated solely to consume or erase legitimately carried food.

[The strict witness](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/tests/qa_w1_l01_to_l10_chain.gd#L478) currently exits as soon as that first order sells. It then combines any direct-belt motion with any increase in cash. This can (a) fail before the direct belt has time to move even if it is capable, or (b) count an unrelated prefilled sale as proof of direct-route service if a fresh packet merely moved. A FIFO example with seven older portions and one fresh arrival still pays the first order from the seven; this illustrates the ambiguity, not a claim of tracked per-portion provenance in the engine.

## Keep two independent assertions

1. **Native earned-flow regression.** Preserve start stock. Record baseline and per-tick direct reservation, direct arrival, storage arrival, counter stock and sold count. First stocked sale is allowed; do not terminate the lane witness there. Continue real orders/production until a direct dispatch increases progress and its arrival increments counter stock exactly once. Keep the original progression and sale-replay checks.
2. **Direct-sale attribution.** In a disposable diagnostic only, reach an empty buffer through legitimate customer sales or use a separately labeled invariant-valid setup. Make the next order attainable through exactly one audited direct-lane route; keep player/worker away and shelf-empty, with no alternative reservation. Stop after one actual direct delivery and the matching sale, verify debit/output/reward counts, then verify on cold reload and reject replay.
3. **Full-buffer control.** Preserve the earlier test of legal storage fallback. After stock frees one slot, verify a subsequent roast physically takes the direct lane, and no duplicate delivery or payment occurs. No loss of prefill or fabricated route clearance.

- actual fixture has one free receiver slot
- actual starting fixture has no in-flight meal
- first paid order fits entirely in prefilled stock
- fresh- and stored-route share an exclusive merge
- strict loop exits as soon as original order is served
- strict assertion does not assert direct arrival
- prefilled can sell before any direct movement
- even a direct arrival into remaining slot need not supply first sale
- empty control with sole direct delivery proves attribution

No changes to prices, ledger fixtures, protected runtime or PR state.

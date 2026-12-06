# Late-order outage acceptance: do not strand the level

Status: Camp integration request. All runtime rows below are NOT RUN. This changes no scheduler, payout, receipt format, customer basket, difficulty, or sale limits.

The pinned L11–50 pack linked from [draft #159](https://github.com/ksolo21-web/HAVENLINE/pull/159) has 591 scheduled demand slots. Each of its 40 levels requires as many eligible completions as it schedules; permanently losing one of those slots without another qualifying order leaves the exit one short. This is a consequence of the authored schedule, not a reproduction of a live scheduler bug. The [native counter capacity notes](counter-meal-feed-acceptance-v1.md) are a separate limitation.

## Three reference routes

| Level | First newly available demand | Before it can be newly issued | Total eligible completions |
| --- | --- | --- | --- |
| 11 | Jerky | All three paid smokehouse steps, reachable producer and attainable inputs | 7 |
| 23 | Caravan | All three paid caravan post steps, reachable producer and attainable inputs | 11 |
| 46 | Contract | All three paid contract board steps, reachable producer and attainable inputs | 21 |

The totals refer to all eligible demands at that level, not solely the new demand type. Verify the exact level-scoped paid receipts; a partial or wrong-level receipt does not satisfy the prerequisite.

1. **Before quote:** Make the confirmed producer or required input route unavailable during one scheduled demand slot. Assert that the system does not issue an unattainable order, credit cash or advance progress. Restore eligibility and prove a qualifying completion for that slot or an approved equivalent. A permanent drop fails if nothing replaces it.
2. **After quote, before settlement:** Remove a required route after a valid quote appears. Preserve the already deposited stock and completion count while the order cannot settle. If the approved policy replaces an order, prove the replacement and retired quote cannot both credit the same progression slot; if it holds the order, prove the original can finish after recovery. This does not choose between policies.
3. **Paid sale, missing response:** After a successful authorized sale, drop the acknowledgement and cold-reopen a disposable profile. Replay the earlier request and then finish the remaining distinct orders. Verify one stock debit, one till credit, one completion, and no duplicate stock, cash, or level progress. Confirm the exit fails at N-1 before the last valid sale and succeeds at N only if all other exit requirements are met. Keep level transition/save evidence separate.
4. **Control:** Run the same level without outage. Compare scheduled count, qualifying completions and exit outcome. Do not require extra purchases, real-money spend, or any new demand quantity to make the recovery pass.

Record source revision, order identities for the disposable fixture only, scoped paid prerequisite receipts, availability before and after disruption, before/after stock and till, and server-accepted revision across restart. A owns schedule and exit composition, C owns accepted sale/progress custody, D owns counter state and presentation. Obtain the shared order identity/recovery contract before editing any shared file; keep dispatch disabled until approved. Independent review must use a real integrated candidate, not this request.

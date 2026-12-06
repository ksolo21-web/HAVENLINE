# Scavenger loss and stock custody: contested-revision acceptance

Status: isolated fixture design. No production custody, combat dispatch, or save publication was changed or tested. No mixed-material allocation or new economy rule is proposed here.

Sources: [Combat proposal and limits](https://github.com/ksolo21-web/HAVENLINE/blob/9af96eb11eca776a0049c716439b1f51f8be76c8/tools/havenline/w1combat/danger_lab.py#L88-L116) and [serial loss test](https://github.com/ksolo21-web/HAVENLINE/blob/9af96eb11eca776a0049c716439b1f51f8be76c8/tools/havenline/w1combat/test_loss_sequence_bounds.py#L10-L48). The serial test updates its simulated state after every proposal; it does not prove that two proposals from one stock revision can be admitted safely.

## Fixed fixture

Use the same eligible player and level instance throughout. Start active at revision R with 24 carried wood, no other wood, 19 reserved for the next objective, 100 eligible harvested this session, a 200-wood level bill and zero prior losses. Generate two distinct eligible scavenger events, A and B, requesting five carried wood each, from the exact same snapshot. Each proposal should independently return five and must not change inventory. The winning commit consumes five once, leaving 19 carried and both cumulative loss counters at five. Reordering A/B must not change these totals. Blindly applying both proposals would leave 14 and exceed both cumulative caps.

| Case | Required evidence at the authorized boundary |
| --- | --- |
| A then B / B then A | The first may commit. The second either fails its revision precondition or is re-evaluated against accepted state and allows zero. Exactly one durable positive loss and exactly 19 wood remain. |
| Restart with pending loser | Write the winner and reopen a disposable profile in a new process before retrying the loser from R. Replaying the winner is a no-op that cannot subtract stock or increment counters. Retrying the loser cannot consume the reserved 19. |
| Unconfirmed publication | Inject a failure before publication, then a separate lost response after publication. The first must not leave a partial debit; the second may recover the already committed outcome but must never apply it twice. Verify positive receipt, counts and stock agree after cold reopen. |
| Explicit new session | Start a valid new session between winner and stale loser. The earlier revision cannot commit. The session counter can reset, but the level counter remains five. Supply eligible wood to bring stock above the reserve again; the full level cap alone must still block a fresh positive loss. |

Use synthetic event IDs and a guarded disposable profile. Record the base and candidate SHAs, order of events, before/after accepted revisions, receipt count, stock, session/level counters, and cold evidence without account identifiers. All runtime rows are NOT RUN. Source arithmetic was checked separately for both event orders with and without a session rollover.

## Ownership and release gate

B proposes only; D projects stock and supplies the custody acceptance witness; C owns trusted admission and save publication. Keep the positive receipt and accepted stock/counters together at the approved authority. Retain A's shared runner as disabled; coordinate the receipt and save contract before changing a shared file. Require independent review of the real integration results, not credit for this design or a mock.

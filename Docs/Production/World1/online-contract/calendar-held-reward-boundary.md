# Calendar unavailable rewards: choose one contract before activation

Status: mock comparison only. Both alternatives preserve the same pinned 30-claim track (30 free Gems and 270 token-minutes). Neither is selected for a release.

## Two different fixture behaviors

- [Godot fixture](https://github.com/ksolo21-web/HAVENLINE/blob/f69378d8437bfbcf4c4dad82f78d0dacc1501d0f/HavenlineLevel1/w1/rewards/calendar_fixture.gd#L73-L105) refuses an unavailable held row before recording a claim. Its preview remains on that step. Its test-only dependency override is not authority for release.
- [Python clock fixture](https://github.com/ksolo21-web/HAVENLINE/blob/f69378d8437bfbcf4c4dad82f78d0dacc1501d0f/tools/havenline/w1online/calendar_clock_fixture.py#L71-L100) accepts that day into a held-asset receipt and advances. The original receipt is immutable; retry and a nonexistent Day 31 cannot turn it into a new entitlement.

## Candidate behaviors and required evidence

| Policy | Player sees | Before release |
| --- | --- | --- |
| Hold the step | On this step, reward not yet available. No day consumed and next step stays locked. | Verify a readiness change allows the same request to succeed without consuming a previous day. Explain the blocker before confirmation. |
| Accept now, fulfill later | Claim accepted; item pending. Later claims continue at the normal daily pace. | Store separate durable fulfillment keyed to the canonical account and stable claim key. Issue at most one entitlement when ready after restart or retry; do not alter the original receipt, claim day, Gems, or grant extra items. Display current availability separately from the immutable claim receipt. |

The [isolated comparison fixture](../../../../tools/havenline/w1online/calendar_held_reward_fixture.py) exercises the Day 23 cosmetic and Day 30 pickup, timeout-equivalent replay, serialized fixture state, hold and readiness, stale/other-account denial, and duplicate fulfillment through the same accepted state. This is not a backend transaction, serialized runtime schema, or concurrent database proof. The fixture does not define delayed material rewards; route those through the separate reviewed storage contract.

Recommendation: use pending fulfillment only after Forge can prove durable exactly-once grant and recovery on two workers. Otherwise, do not activate the held reward path. Compass chooses the player-facing policy; Forge owns authorization, durability and after-restart recovery; Lane C owns the fixture and claim status contract. Use the existing L27 transport gates after any approved pickup entitlement. No ride, inventory, normal truck or garage purchase is granted or waived by this test. A and Warden still must verify the claim sheet, reward surface, and mobile acceptance.

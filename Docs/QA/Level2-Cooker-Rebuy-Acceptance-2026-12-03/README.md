# Level 2 cooker destruction: align the test with the buy-again rule

Source audit: eight checks against #137 at `b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2`. The [campaign suite](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/tests/qa_w1_l01_to_l10_chain.gd#L550-L567) destroys the cooker, expects its full 12 wood / 8 stone quote, then calls the repair service and requires it to restore 28 HP. The [service](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/field_raid_sites.gd#L175-L219) records a repair outcome, not a fresh purchase; the [raid director](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/field_raid_director.gd#L77-L99) removes the damage and records repair spend. Exact price and full HP therefore do not prove that the cooker was repurchased.

Acceptance:

- Keep the genuine partial-damage repair and exact debit checks (drill and a nonzero-HP cooker). Retain an independently repairable gate/fence control.
- Destroy the cooker through the existing scenario. Check that both repair entry points refuse it, consume no resources and leave it disabled. Check that it does not keep processing offline.
- Follow the price and normal placement path for a Tier 1 replacement. Require a fresh purchase-specific receipt, one authorized debit and no repair receipt. For an upgraded fixture, assert no previous-tier benefit survives replacement.
- Reopen at zero HP, after payment and after one rejected duplicate action. Confirm that the same replacement cannot be charged or granted twice. Keep the rest of the Level 2 chain and order assertions unchanged.

Source evidence only; no playtest rerun or edits to PR #137, production prices, scene or workflow.

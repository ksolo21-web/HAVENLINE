# Level 7 direct meal belt: cold-reopen and legacy guard

Exact [draft #137](https://github.com/ksolo21-web/HAVENLINE/pull/137) head `b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2`. Its current report records eight of ten strict entries passing. L7 and the full chain still fail the expected direct lane. A separate serial-route diagnostic reached pending L11 and accounted for 2,516 bundles. This note is a **12/12 source and contract audit**, not a second native full-chain pass.

The L7 purchase explicitly says cooker → counter. The L9 supply line is a later, separate 16 wood + 12 stone purchase. [Current eligibility](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/field_logistics.gd#L15) needs both for the direct lane. [Runtime](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/field_conveyors.gd#L82) and [save validation](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/field_logistics.gd#L73) must use the same trusted campaign/receipt rule, or a moving roast can save but not reopen. A blanket rule change would break the [v8 serial control](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/tests/qa_connected_camp_lines.gd#L148), which moves an existing roast at progress 0.42 onto the serial leg, not the direct leg.

## Narrow test sequence

1. Earn L7 normally. With just the meal line bought, require a physical route, a direct reservation leaving the cooker, and strictly increasing direct-lane progress. Cold restart at progress above zero, with unfinished sale. Require restored progress, actual arrival, one sale and one payment. Stock + in-transit + sold totals must equal output. No early L9 receipt, no truck.
2. Fill the counter buffer and test the next roast's shelf fallback; this is an intentional path, not a failed direct route. Continue after freeing one slot and check the direct and stored legs cannot both reserve the same merge. Repeat with the route temporarily disconnected and reconnect without duplicate sale or phantom goods.
3. Pay the L9 supply line exactly once, then cold reopen. Verify L7 direct still works and L9 wood/stone feeder lanes don't activate early.
4. Preserve both older serial-only controls and preserve the v8 roast at 0.42. A synthetic direct packet without a valid campaign receipt must be rejected. Avoid using solely the presence of a campaign dictionary as authorization; the settlement loop can initialize it for an older Level 2 journal.
5. If eligibility depends on anything other than paid receipts, verify [route invalidation](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/field_conveyors.gd#L94) with identical purchase count and counter-active status. Its fast path currently compares only those two keys; eligibility may change without a route rebuild. Require a real path with length above zero, not just `line_live`.

## Source checks

- L7 sells direct cooker-to-counter
- L9 supply remains separately paid
- Direct currently needs both
- Serial counter delivery remains separate
- Live lanes route through this rule
- Restoration calls same rule on in-flight lanes
- Legacy migration assigns in-flight direct meal to shelf leg
- Dispatch can route full buffer to storage
- Merge reserves one in-flight meal
- Routing uses positive route length, not simply ownership
- Current route cache key omits level and campaign marker
- Strict path observes direct progress

No production files, offers, workflows or PR settings changed.

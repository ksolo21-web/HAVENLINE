# T12 | World 1 budget and purchase-order check

**Use this as current-code evidence, not as the 10×50 campaign's price list.** The table comes from exercising the actual Level 1 inventory, prerequisites, purchases and snapshot loader at `cec9ec89096b4e2bfb7494456f6b4a0c06da8980`. The harness supplied unique synthetic collection tokens in memory to isolate costs. It did not harvest those quantities, touch a save, place new levels, or authorize new offers.

| Milestone or equivalent order | Cumulative wood bundles | Stone | Meat |
| --- | ---: | ---: | ---: |
| Hearth + first expansion + three storehouse stages + east expansion | 72 | 22 | 5 |
| Same camp plus cooker | 84 | 30 | 5 |
| Same plus saw and quarry drill | 108 | 48 | 5 |
| East camp + garage + truck; no cooker, saw, drill or belts | 114 | 50 | 5 |
| East camp + three machines + both belts + garage + truck; garage completed before at least one belt | 176 | 94 | 5 |
| Same completed features; both belts completed before garage | 182 | 98 | 5 |

Totals are minimum purchase debits for the displayed order only. They exclude reserve stock, processing input, optional rescue (8 wood bundles on a new profile), tower, axes, damage, fuel, any historical paid price, and any proposed T11 shelter offer. The display uses ten raw units per bundle for these resources.

## Order-sensitive truck quote

Both tested routes reach the same owned features and the same truck, but the garage freezes the truck's quote. Buying both conveyors first increases the truck from **24 wood + 16 stone** to **30 wood + 20 stone**. Buying the garage after only one conveyor still freezes the lower quote, even when the second conveyor is present before buying the truck. No metal is charged on either fresh quote in this build; the increment applies only to resource keys already on the native bill. The exact quote survives a snapshot round-trip. This confirms the implementation, not whether the order premium has sufficient player value or is explained in the UI.

**Recommendation for the new campaign:** Don't make automation-first the only path to a truck when that order costs more for the same reward. Either remove the order premium for new contracts, or disclose both routes and the different quote before players commit and give the higher-price route a measurable benefit. Preserve legitimate locked/part-paid and owned historical contracts. Verify quote disclosure and the trade-off before turning the draft sequence into unlock gates. This audit does not add a particular pet, tower, or rescue as a new requirement.

For the first release, also test actual sourcing at the point of purchase. The early stone bill comes before stone shelf access, so a future stored-only transaction cannot silently replace the native carried path there. The starter shelf already accepts meat and fuel; the reinforced tier opens mineral storage; the advanced tier gates east expansion. Don't give a newer tier sole credit for a capability the player already has. Separately verify a reachable fuel source before the next truck refill and an on-foot recovery path for a stranded vehicle. This test does not establish tank funding or fuel access.

Replay on the pinned source with `T12_LEVEL1_PROJECT=/path/to/HavenlineLevel1 bash run.sh`. The runner does not boot the field and isolates the engine's log/cache locations.

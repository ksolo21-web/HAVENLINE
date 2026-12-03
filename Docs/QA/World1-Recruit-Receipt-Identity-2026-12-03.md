# World 1 survivor recruitment: level-scoped receipt identity

Data source: [L1–10](https://github.com/ksolo21-web/HAVENLINE/blob/2a94f59d1989a36f433c3e9a11d10bee1da7f0dc/Data/levels/world1_l01_l10.json) and [L11–50](https://github.com/ksolo21-web/HAVENLINE/blob/2a94f59d1989a36f433c3e9a11d10bee1da7f0dc/Data/levels/world1_l11_l50.json), both the exact #118 head. Current runtime comparison: [Level 1 inventory](https://github.com/ksolo21-web/HAVENLINE/blob/5b05f3c58eff08c098fa0849c4b7849f1d84fb24/HavenlineLevel1/field_inventory.gd#L276-L297) in the #117 merge preview. This is a data audit and reference model, not a native loader test.

There are 984 item rows and 980 unique item IDs. Only `survivor_recruit` repeats. The five same-ID, same-price offers are distinct transitions:

| Level | Paid recruit capacity before → after | Wood due |
|---|---|---:|
| 6 | 1 → 2 | 8 |
| 14 | 2 → 3 | 8 |
| 22 | 3 → 4 | 8 |
| 30 | 4 → 5 | 8 |
| 38 | 5 → 6 | 8 |

The current Level 1 inventory tracks `paid[id]` and computes completion by item ID; it does not implement these L6–38 offers. Extending that lookup unchanged to a campaign-wide ledger would make the L6 receipt satisfy later recruit checkouts. A 13-assertion reference probe modeled 3 wood paid, serialized reopen, then the remaining 5 and an immediate replay attempt at each level. Item-only keys paid one offer and left 32 wood plus two survivors; keys scoped by world, level and item paid exactly five, recorded five distinct receipts, spent 40 wood, and reached six survivors without replay.

Loader acceptance: retain the authored item IDs. Scope repeatable purchase instances and partial tender by world/level/item. Keep carried persistent ownership separate, so this fix does not rebill buildings or the truck. Prove the five recruit purchases through ordinary gameplay with cold reopen mid-tender, after completion, and after level handoff; also prove replacing a fallen survivor neither increments the campaign recruitment count nor sets a later unlock receipt. The example key format is not a saved-schema decision. No game or data files changed.

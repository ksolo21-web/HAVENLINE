# World 1 rev 7: runtime boundaries for reviewer handoff

Read-only preflight against [T85 rev 7](https://github.com/ksolo21-web/HAVENLINE/blob/ca21ddd39b9c6659b492fc196e8892597fa8c4b6/Docs/Design/T85-world1-economy-model.md) and [Compass L1–10](https://github.com/ksolo21-web/HAVENLINE/blob/18f8dc3b9a45c294867b45fdfe90a898d9d2b358/Data/levels/world1_l01_l10.json). Compared the pinned CSVs and inspected `Model.levels[].items` with the matching configuration. Earlier playtest evidence cannot certify the new loader.

- Fresh L10: both sources have only two works orders, no garage or truck; total 353 bundles. Separately test a migrated L10+ save with an already owned truck and preserve ownership without injecting a new receipt.
- L11 entry: new full bill includes 21 coal and 17 fuel; the first smokehouse step still needs one of each. The previously recorded on-foot 27 coal/18 fuel covers those two full bill totals numerically but does not prove the new payment works.
- L27 fresh zero-stock: verify access to crude and the active refinery rubber recipe before the truck purchase. The pinned garage bill is 30 wood + 20 stone + 12 planks + 8 blocks; the truck is 32 metal + 24 fuel + 24 rubber + 12 coal. Starting at zero requires at least 48 crude just for those 24 fuel and 24 rubber at the draft's 1:1 ratios (not for the entire L27 bill). Toggle recipes mid-queue, reopen and verify no duplicate or lost crude, fuel or rubber; verify rubber is never credited offline. Truck ownership at end of L27 and L28 boost are separate tests. L31 again bills rubber after three levels with none.
- Keep metrics labeled: L11 31.7 min is the typical active median, while the CSV's deterministic `Model min` is 102.8. NG1 uses the destination bill minus new content, not the unadjusted total.

No changes to PR #118, PR #119, prices, regeneration scripts, gameplay or workflows. This does not advance merge authorization.

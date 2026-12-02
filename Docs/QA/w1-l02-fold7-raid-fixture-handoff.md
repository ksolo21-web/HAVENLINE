# World 1: Fold7 timing and Level 2 raid fixture

Use the [pinned L1–10 acceptance spec](https://github.com/ksolo21-web/HAVENLINE/blob/b9f0d0fa193c31da07866762814622d1c93581bf/Docs/Design/L1-10-level-spec.md#L194-L206), not a cap derived from the [rev 6 simulator](https://github.com/ksolo21-web/HAVENLINE/blob/dab2daa4f01222995bf5d2537ef71c0f877588e3/sim/economy_w1_levels.csv).

| Level | Authored Fold7 cap | Twice rev 6 model estimate (not the cap) |
| --- | ---: | ---: |
| 2 | 1,440 s | 1,416 s |
| 3 | 1,560 s | 1,584 s |

The pinned early CSV and rev 6 CSV agree on all shared non-timing fields. Eight numeric timing cells differ: L2 model/p50/p90 12.0 → 11.8; L3 model/p50/p90 13.0 → 13.2; L8 p90 18.2 → 18.0; L10 p50 20.3 → 20.5. Both model totals are 157.4 minutes.

For the timed L2 device test, use the documented debug-only fixture: tower completion + 120 s to warning, then the full 300 s warning, seed 113002. Separately test an ordinary save across the level boundary: tower completion + 1,200 s to warning, then 300 s to the earliest natural attack. Even a tower built at time zero cannot produce a natural attack by the 1,440 s device test cap. Keep the test injection out of ordinary play and record which mode produced each result.

Source reconciliation only. No prices, cap values, gameplay, workflow, or pull-request changes. No physical device result.

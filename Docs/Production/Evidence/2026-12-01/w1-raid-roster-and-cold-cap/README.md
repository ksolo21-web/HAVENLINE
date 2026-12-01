# World 1 raid roster and gate-health integration boundary

Compared exact rebased draft data from [#118 head fdd03ff2](https://github.com/ksolo21-web/HAVENLINE/tree/fdd03ff288d5984347769a8860b15ab208654283) with a real desktop runtime on tracked Level1 tree `98452ed03810338e1c18132a50ea97e09cb99bc2` (commit `461084002b78869c1d655f056ad278adc9cdf652`). Neither draft nor game was updated. This witness covers the code before integrating the later-level raid and save contracts, not a defect observed in a live Level 11 game.

| Levels in #118 | Total raiders | Included alphas | Gate HP |
| --- | ---: | ---: | ---: |
| 1–10 | 3 | 1 | 26 |
| 11–20 | 7 | 1 | 50 |
| 21–30 | 8 | 2 | 52 |
| 31–40 | 10 | 2 | 54 |
| 41–50 | 10 | 3 | 56 |

The native first raid actually spawned 3 with 1 alpha and the repeat spawned 4 with 1 alpha. Both cold reopens retained the complete canonical roster and 26 HP. Adding a uniquely identified fifth row to the active-raid restore input was rejected without replacing the live roster. The director also rejected 49 HP remaining on a gate, a valid damaged state for draft L11's 50 HP gate but not for this build. Thus changing the number spawned alone would not make L11–50 compatible. The observed native 4-cap is for live raid members in addition to separately tracked ambient wolves; the authored totals include alphas and are not ambient counts.

18/18 Godot witness checks passed, plus pinned JSON comparison. Prerequisite camp purchases, player location and timer are staged. Spawn count, alpha selection, metadata and save/reopen are native; the repeat fixture stages the previous-raid count. The extra restore row is a negative fixture, not a spawned fifth wolf. No physical Fold7 performance claim.

Review acceptance for the loader owner: on L11/L21/L31/L41, apply the corresponding authored total, alpha count and gate health at the correct entitlement; cold restart mid-raid with distinct living IDs and damaged HP, retaining the actual prior clock/phase and avoiding duplicate spawn. Check transitions for under- and over-count, migration of older live raids, and L1's existing first/repeat rules separately. Do not loosen admission globally or retune any authored rows based on this witness.

Run `bash run.sh IMPORTED_HAVENLINE_LEVEL1` and separately with `--repeat` using Godot 4.7.2. Run `python3 compare_draft.py PINNED_CHECKOUT/Data/levels` for the read-only comparison.

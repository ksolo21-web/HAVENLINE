# T85 rev 6 offline and daily integration: source reconciliation

Read-only check of Compass rev 6 at `dab2daa4f01222995bf5d2537ef71c0f877588e3`. PR #118 was still `fdd03ff288d5984347769a8860b15ab208654283` and PR #119 was still open at `b9f0d0fa193c31da07866762814622d1c93581bf` when checked. This evidence does not authorize or perform regeneration.

## Confirmed source values

- No L1–10 offline/daily credit. From L11, offline production is 0.5× active eligible rates, capped at 8 h; cap becomes 12 h only after the L21 storehouse upgrade is owned (rule enabled). Eligible raw keys are wood, stone, meat, coal, slate, metal and crude. Saw/drill are represented by raw inputs in the simulator; do not also credit their finished planks/blocks on top of those inputs. Coal kiln participates once available. Steel/frame crafting, customer orders, building and raids remain active-only; the raid clock pauses while away.
- Three optional daily goals/day, 5 minutes of materials per completed goal, with a bank of up to three days (nine goals). The numerical config and design doc agree on **5**, and the simulator multiplies that field by 60. The adjacent JSON `_daily_note` still says ~7; do not copy that description into level data. The simulator assigns persona completions from its daily schedule; it does not read `daily_bank_days` or model a player's banked goal claim/replay. Do not read a pacing pass as bank implementation evidence.

Source links: [design §3c](https://github.com/ksolo21-web/HAVENLINE/blob/dab2daa4f01222995bf5d2537ef71c0f877588e3/Docs/Design/T85-world1-economy-model.md), [configuration](https://github.com/ksolo21-web/HAVENLINE/blob/dab2daa4f01222995bf5d2537ef71c0f877588e3/sim/economy_w1.json#L1042-L1077), [operational simulator](https://github.com/ksolo21-web/HAVENLINE/blob/dab2daa4f01222995bf5d2537ef71c0f877588e3/sim/economy_sim.py#L741-L777). `source-checks.json` records ten source assertions, not runtime tests or another economy simulation.

## Proposed runtime acceptance, no new tuning

1. End L10 with a returning profile before the intro: no offline/daily credit. Enter L11 and test elapsed time at zero, a backward clock, just below and above 8 h, and a second load of the same return checkpoint. Exact balances should neither multiply nor expire after the cap, and time away must not change the raid, equipment HP or demand queue.
2. At L21, compare eligible production before and after the actual owned receipt using the same 10-hour and 14-hour absence. Expected credited spans: 8h vs 10h; 8h vs 12h. A visible badge without ownership is not sufficient. An interrupted summary presentation must not reissue production.
3. Complete a genuine goal and separately exercise a missed-day bank with more than three days accumulated. Assert no more than nine pending, the configured five-minute payout only once per completed goal even after restart, and no progress/timer gate if the player skips every goal or plays continuously. Use source-defined rates instead of substituting a fixed bundle award; distinct goals need stable identity so retry cannot double-pay.
4. At L31 and L41 with funded materials and owned production assets, use an overnight fixture and prove no steel or frame appears while away, then run the approved active recipes. Prove no production for unbuilt sources and no duplicate raw/processed accounting.

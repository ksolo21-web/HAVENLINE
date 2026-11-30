# T12 | Earned legacy Level 2 survives in the current game

**Scoped compatibility pass.** The old game [dcad2f22](https://github.com/ksolo21-web/HAVENLINE/commit/dcad2f2201af34af1fe64dd2f35160c601e1cb81) itself earned the old Level 2 preview and wrote its unmodified version 6 save. The exact current review game [cec9ec89](https://github.com/ksolo21-web/HAVENLINE/commit/cec9ec89096b4e2bfb7494456f6b4a0c06da8980) restored that already-earned level without requiring or granting separately paid later machines. It wrote a version 14 save on the application-pause callback, and a new process restored it again. No player saves edited; no game runtime edits.

- Origin: 516 verified old project files, tree `65dc57859e75d2c9bb61b493d52a132ea6cbe920`. The same disposable lineage began at the [earned v6 hearth](LEGACY-WRITER-HEARTH-BOOTSTRAP.md). Real touch steering, automatic tool contact, travel, production, sale and displayed Continue. No injected stock, receipt, enemy, owner flag or save payload. It was completed over multiple processes, not a single uninterrupted recording.
- Old progress: actual west quarry at (-6, 3), first expansion and storehouse, real deposit, 8 wood rescue, first durable worker token `wood-153`. The player then paid the remaining old purchases. The old offer order was hearth, west expansion, three warehouse tiers, east expansion, axes, watchtower. The original cook and workshops inside the paid camp produced recorded outputs without those later purchase IDs; the actual customer paid for a cooked meal. The old Continue button was touched in a fresh process, the v6 file held exactly Level 2, and the old executable restored it again.
- Exact old file at the forward-read boundary: SHA-256 `03105eae65f5643b6220c5431137862024b4b9cfff9b1f2c9930ce43d75d09d9`. Both copies had identical bytes beforehand; the legacy source file retained that digest after the modern run. Review project tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`.
- The modern load retains all eight paid purchases, 19 worker deliveries and their tokens, 2 owl hits, 1 wood output, 4 stone outputs, 5 cooked and 1 sold. The old equipped owl did not charge new meat. The old worker's cargo in transit still reads `wood` in both modern sessions; this check does not claim that the cargo was unloaded. The original sale became one coin in storage, with zero duplicate coins on the player, counter or survivor. The level did not downgrade or show a second Continue prompt.
- Negative control: an actual other old-game sale save with all eight offers but **no Continue press** stayed Level 1 in the current reader. It retained the valid sale and worker receipts, and did not inherit the legacy exception or offer Continue with the modern machine purchases missing.

| Evidence | Checks |
| --- | ---: |
| Early store and same-save cold read | 15/15 |
| Rescue, worker delivery and cold read | 12/12 |
| Original eight offers and cold read | 17/17 |
| Old prepared sale, touch Continue and old Level 2 reopen | 8/8 |
| Current load, pause save and cold V14 reopen | 16/16 |
| Earned old sale without Continue does not unlock Level 2 | 3/3 |

The older mixed workshop attempt contains an honest red waypoint: direct walking toward the wood worktop was blocked. The ongoing settlement nevertheless recorded the required wood output while the player had reached the stone and cooker stations and held the cooked meal. The resumed route used the eastern aisle and succeeded. An initial southern quarry assumption on the old map located no stone; the verified run used the actual west quarry. Numeric comparison in the forward probe normalizes JSON numeric reads to integer ledger counts and compares ordered worker tokens directly.

This closes the **already-earned old preview compatibility case on these two exact source pins**. It does not close T12, freeze later level placements, approve T14, certify Android gameplay, or authorize a merge/release. Handoff: use the exact old project and a marked earned-hearth copy with the supplied store, rescue, camp and finish runners. After older Continue, use a byte-exact copy (not the original) with `T12_LEGACY_LEVEL1_PROJECT` set to the current exact project, then `run-legacy-finish.sh --forward` and `--forward-cold`.

# T12 | Earned survivor cash pickup and banking

**Scoped gameplay witness, not T12 acceptance.** Native, unmodified Godot source [cec9ec89](https://github.com/ksolo21-web/HAVENLINE/commit/cec9ec89096b4e2bfb7494456f6b4a0c06da8980), Level 1 tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`. Godot 4.7.2 headless at fixed 60 simulation ticks; no graphics, audio, accessibility or device performance claims. External QA observer only. No personal save, production source, machine requirements, or progression data changed.

The input is the disposable, natively earned same-camp first-sale profile from [same-camp rescue and bank lane](SAME-CAMP-RESCUE-SALE-BANK.md), **before player banking**, with one customer served, one coin held by the player, real rescue and delivery token `wood-91`, and paid cooker. Its exact save SHA-256 is `c2df94340c8acd99c5c3092e695f2ad61aee689d4a1fca95896081a64d0a8a84`. The harness is not a generator for that seed. A stationary diagnostic at the saved counter stance collected later cash as the player; the actual witness instead leaves the counter by native touch and keeps the player outside both counter service and depot loading areas, with their original one coin untouched. The harness does not direct the survivor, teleport it or invoke ledger transactions.

| Evidence | Checks |
| --- | ---: |
| Live paid orders; survivor gathers cash at service and walks to warehouse | 10/10 |
| Cold reopen after uninterrupted survivor deposit | 4/4 |
| Separate cold launch from exact disk checkpoint obtained when the survivor picked up its coins | 5/5 |
| Cold reopen after resumed deposit | 4/4 |

Three later meal sales put three coins on the counter. At observer tick 3160, the survivor was on the service spot; counter 3→0 and survivor 0→3. At tick 3410, the survivor was in the depot area; survivor 3→0 and warehouse 0→3. Two concurrent later sales left two uncollected counter coins; warehouse 3 + counter 2 + player 1 = total earned 6. Every observed tick balanced. This is separate from the previous player-bank witness.

The restart lane copies the actual native-format disk write byte-for-byte at pickup, without changing its payload. Pickup checkpoint SHA-256: `7e5643d7686b6fbc42ea64488725cf1a80a780276ab65f1005a17b4ea33bcef6`. The new process restored 3 coins on the survivor and 1 on the player, with zero in the warehouse or on the counter. The survivor completed its own walk and deposited the same three coins once. The next process restored warehouse 3 and player 1; the checked 90 subsequent ticks did not re-issue that deposit. This tests cold restart between pickup and deposit, not a killed write, formatting migration, or exhaustive customer demand coverage. No register, prices, worker behavior or validation rules were added or changed.

Replay: `T12_LEVEL1_PROJECT=/path/to/exact/HavenlineLevel1 T12_WORKER_CASH_PROFILE=/path/to/marked-disposable-first-sale-copy bash run-worker-cash.sh`. The successful run leaves `earned-survivor-cash-inflight.json` next to the disposable save. For the restart lane, copy those bytes as `field-inventory-v1.json` to a separately marked disposable profile and run with `--midflight`; finish each lane with `--cold`. The runner requires the same `L1-DISPOSABLE` marker as the earlier witnesses. Raw logs below are four separate launches.

# World 1 Level 11: manual oil-well refill and refinery witness

Scope: isolated QA on the earned Level 11 journal from the exact automated #142 merge `2bd2f5eff37d2971fa5fa4f118c54b29ce9ecd78` (game tree `a37247866e4b5bac57306ed0f54675755675c8e0`). Journal SHA-256 `5624a48de4a17141838f335875b431339b9a86d5272adb3c1454dcf12a38a597`. No production changes. Godot 4.7.2, three distinct launches, 57 explicit assertions passed.

| Launch | Actual result |
|---|---|
| Drain | Zero crude and fuel initially, no truck; 10 ray-validated pry contacts and native pickups. Tenth contact starts 90 seconds. At 60 seconds remaining, the save contains 10 refined fuel, an empty well, and unchanged receipts. |
| Resume | Cold restart restores 60 seconds, not a fresh or pre-filled well. Zero stock at one second remaining; stock jumps to 10 at zero. Seven further pry/pickup/deposit/refining operations produce 17 total fuel. |
| Confirm | Third launch reloads 17 fuel, zero loose crude, 17 refinery batch receipts, three crude left at the well, and no truck. |

Reproduce with the exact source and earned journal above. Copy the journal into a new game-recognized disposable QA directory (the native test profile must pass its marker/format checks; never use a player save). With a fresh XDG data/config/cache directory, run the adjacent script sequentially with the same marked profile and user arguments `--drain`, `--resume`, `--final`, plus the normal `--l1-disposable-profile=` argument. Use headless Godot with fixed 60 fps and Dummy audio.

The harness stages the actor at the contact/pickup/deposit approaches and advances simulation time explicitly. It is not a wall-clock pace test, a continuous walk, an offline-refill test, Fold7 validation, or a smokehouse purchase. The merged Level 11 bill requires 17 fuel and 21 coal, but this test validates only manual fuel supply and persistence. The separate [rev7 passive extractor assumption](https://github.com/ksolo21-web/HAVENLINE/blob/0c6ef5ea8c53ccd93e1936b3be4a1b3c1e5bb04a/sim/economy_w1.json#L1084-L1114) is not proven by the manual well, and the [layout proposal](https://github.com/ksolo21-web/HAVENLINE/pull/144) does not certify that supply. Before measuring economy pacing, separate manual, passive, and carried stock. No balance edit proposed.

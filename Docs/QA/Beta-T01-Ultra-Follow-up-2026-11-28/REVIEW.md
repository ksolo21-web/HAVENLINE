# T01 Ultra memory follow-up

The Level 1 opening selects the current Character 1 model directly. The older model loads only in the legacy opening that uses it. This removes its 4K texture maps from ordinary Level 1 play. The active character, tree assets, scene staging, and Ultra settings match the selected visual baseline.

- Selected visual baseline `43707b205226e39b17d26e4c04113db843a1953b`
- Memory candidate `e40c6041573ae02ce8756765ec37bada60464cec`
- Task policy and budgets verified on main `a4e643aeb563b6f9cfda8b840c0651d13326eec8`
- Active package plan checked against draft PR 109 at `4bce3d6f5faeb9258e26f0fc810bc85773d47d36`

## Native Ultra lab

Each result covers four ordinary rendered frames in each of four gameplay states at 3840×2160 internal resolution, scale 1, and 4× MSAA. The baseline and follow-up used Godot 4.7.2 with Mesa llvmpipe. Scheduler timings include work the software renderer performs on Godot's main thread.

| Metric | Selected visual baseline | Memory candidate | T01 limit |
| --- | ---: | ---: | ---: |
| Process high-water memory, MiB | 2,637.78 | 2,374.44 | 2,560 |
| RenderingServer texture allocation, MiB | 1,021.73 | 829.73 | 1,024 |
| Peak draw calls | 487 | 487 | 650 |
| Peak submitted primitives | 735,648 | 735,644 | 2,000,000 |
| Worst scene's nearest-rank p95 main-thread CPU, ms | 837.47 | 919.29 | 10 |
| Private aligned and signed arm64 APK, bytes | 299,277,570 | 299,277,570 | 1,500,000,000 |

Peak process memory fell by 263.34 MiB and texture allocation by 192 MiB. On the memory candidate, main-thread viewport work reached 914.12 ms. The measured portion outside viewport submission peaked at 7.49 ms. The original performance gate still records a CPU failure. GPU time and sustained phone frame rate remain unmeasured. The Android export was used for size and signing verification in an isolated profile.

An 8-meter spatial batching experiment reached 757 draw calls, 1,271,516 submitted primitives and 1,052.99 ms software-rendered main-thread CPU. The candidate uses the selected baseline's forest batching. See `SpatialExperiment/` for the isolated patch and lab traces.

## Gameplay and accessibility

The west, east, and alternate south touch replays reached all 26 waypoints. The west replay harvested the bank, moved away, then returned to the same resource after its five-second regrowth. The west and east also exercised resizing and the accessibility settings during movement. All 249 accessibility checks passed across the headless and native-raster suites.

Eleven of twelve broader regression suites passed. The warehouse display check for one million wood with overflowing stone and meat still reproduces on the selected baseline. The two founding frames matched across the player, trees and camp. The changed pixels were confined to small far-right patches with moving tracks in the snow.

The selected baseline retains its existing exact-10 C2 verdict. The full review of the integrated canopy and memory candidate is in [Integrated/REVIEW.md](Integrated/REVIEW.md).

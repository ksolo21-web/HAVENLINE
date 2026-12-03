# T09 harvesting review checkpoint

The fuel salvage route passes gameplay and accessibility verification. **T09 remains open at the motion gate.** The independent worker playback and surface scans show the two-handed tools intersecting the forester’s coat.

## Gameplay

- An automatic right-hand pry dismantles fuel at a snow-side cache. The player's orbit returns immediately when they move away. Natural resources use the player's orbit and survivors use their two-handed axe and pickaxe, per the owner's direction.
- The cache releases one physical can per accepted strike, with 0.70 seconds between repeated receipts. It holds ten cans and refills after 90 played seconds. An interrupted or out-of-range strike yields zero.
- Fuel travels through the existing pickup, pack, storehouse apron and shelf flow. The starter storehouse has a fuel shelf with ordinary proximity withdrawal. The upper HUD and Pack and Storage views show whole can counts, separate from coal.
- The canister came from the owner's orange-can turnaround via Meshy T2 and N1 for 15 credits. The pry uses the historical authored GLB with its vertex colors enabled. The cache reuses Havenline's painted cargo crate to make the fuel site recognizable. [Owner render](https://github.com/ksolo21-web/HAVENLINE/blob/a868ae89cdf2f120b478aa0a48fff35e09cc465c/Docs/Design/ResourceTurnarounds/2026-11-23/reviewed-concepts/06-fuel.png)

## Verification

- All four current playable characters completed the ten-can touch route, cold reload, warehouse deposit and shelf withdrawal. Each also landed a real strike from eight directions at the cache in the bearing fixture. Out-of-range control cases kept the orbit active.
- All 41 wood and mining checks passed for wood, stone, slate, metal and coal. A separate 10-check custody run covered hidden-lead cancellation, a loose can across a cold restart, and a competing save writer. An actual version-13 journal reopened into version 14 with its original wood and coal.
- The 95 accessibility checks passed. Six software-rendered viewport cases covered touch access to Pack, caption clearance, large text and reduced motion. Ultra 3840×2160 was captured at render scale 1.0, including a 2× close view. The native route also exercised a two-pointer pinch through the game’s touch input. The combined performance run and test app follow T10.
- The effects bus carried both accepted pry contacts and both physical drop cues in the audio fixture. Muted and reduced-motion play retain the contact caption. [Structured verification](Verification.json)

## Motion disposition

Character 1's opening pry and repeat use a stable grip on the lower orange handle, the actual hook face and a recovery path outside the coat. The independent geometry scan covered 84 physics frames. Its seven-angle native playback and separately reported surface tests are bound to this runtime. All four playable choices were verified for gameplay contact. [Lead playback](Motion/Lead-pry-seven-angles.mp4) · [Independent review](Independent-review.md)

The forester maintained both tool grips and struck a tree and quarry on camera. The axe intersected coat faces in 82 of 93 sampled poses. The pick did so in 93 of 93. The suspected head contact was a camera projection, and the mesh test found zero head intersections. Tested pose-only changes either retained cloth intersections, introduced head intersections or lost actual harvesting contact. The existing worker pose remains in this candidate pending a correction that clears the complete cycle and still lands on its target. [Forester playback](Motion/Forester-six-angles.mp4) · [Coat intersection evidence](Motion/Forester-handle-intersections.jpg)

These checks support a functional review checkpoint. The strict reference-sensitive grade remains open.

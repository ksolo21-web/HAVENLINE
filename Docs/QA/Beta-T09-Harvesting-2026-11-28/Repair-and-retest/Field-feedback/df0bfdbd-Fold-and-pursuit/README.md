# T09 adaptive gameplay and combat

This folder accompanies Havenline candidate `df0bfdbd8fd3c2dcac606ca81f4db54d00979114`, game tree `a100923adb9bd70221203af5c36b348479d25ca0`. All 977 registered files in the game used for the final adaptive replays matched the GitHub tree. The captures were made on November 29, 2026 UTC.

## Adaptive gameplay

The Fold7 portrait photographs show an actual wolf hit after the player struck a stone quarry. Before the correction, the Storehouse strip covered the point of impact and 41.03% of the visible rock. The right-hand position clears the rock. Both runs use the same input and capture schedule. The game camera accounts for visible HUD panels when it composes the shot, so the scenery can shift slightly between revisions.

The tests use ordinary touch movement, two-finger camera zoom, and the in-game Storage tab. A legitimate paid-camp checkpoint supplies the Storehouse. The fixture registers known inventory quantities, positions a quarry and a wolf, and runs ordinary game physics for mining, combat and camera motion. The occupied-pixel measurement rasterizes the actual registered quarry geometry, and checks the last contact accepted by the game. The earlier hit can leave the camera as the player runs to the wolf.

The seven base software aspect ratios include two phones, two tablets, a legacy inner display, and Galaxy Z Fold7 cover and inner configurations. Rotating three of them produces ten oriented rasters. Six full gameplay runs cover normal and large interfaces, normal and pinched views, and a runner who either stays at the quarry or moves away to the attacking wolf. The native screenshots use Godot 4.7.2 on Linux with Mesa software rendering. Physical display density, cutouts, hinge behavior, refresh rate and device performance were outside this software-layout test.

## Combat state and retreat

An engaged wolf briefly enters its guard pose between recovery or stagger and its next windup. The preceding build dropped the near-threat chip and requested field music for one 60 Hz physics tick twice in the same encounter, even though the living wolf still targeted the player at 1.66 metres. The current candidate keeps the warning and threat score throughout those transitions. Fresh scenarios also check that both clear when the player kills the wolf with the orbiting tool, outruns its leash or crosses the open gate into the purchased camp. The mixer trace records the requested music state without making a perceptual claim about volume during a single frame.

## Evidence

`Adaptive-native-recheck.zip` contains the 60-view report, input fixtures, measured contact points and projected geometry, separate native images, file hashes, dates, engine logs, source equality, stock-panel readings and the paid return journey. `Fold7-portrait-before-after.jpg` presents the affected screen configuration. `Engaged-guard-and-geometry.zip` contains the independent combat timelines, recorded state changes, controls, withdrawal cases, and earlier input-equivalent rehearsal. Its 40 rehearsal scene runs matched every release gameplay file. The sole differing file in that rehearsal was the stand-alone test `qa_world_combat.gd`. The final adaptive pack was replayed directly from the complete frozen checkout.

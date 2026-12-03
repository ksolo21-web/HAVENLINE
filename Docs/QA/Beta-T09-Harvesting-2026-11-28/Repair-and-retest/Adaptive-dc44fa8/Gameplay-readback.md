# Gathering under threat on the final field scene

The gameplay camera keeps the lead, the attacking wolf and the active quarry in view during harvesting and during three live window resizes. The paid-camp route starts with a staged 42-unit mixed load to stress the same activity at higher inventory counts.

| Recording | What to watch |
| --- | --- |
| [Fold and return](Adaptive-fold-return.mp4) | A 2× touch pinch starts in portrait. The live window becomes square, widens to landscape and returns to portrait while the attack is in progress. The same quarry, wolf, objective, health value and damage caption remain readable. |
| [Portrait at 2×](Adaptive-portrait.mp4) | The lead lands three gathering hits, takes two bites and then collects six stone and two meat. Larger UI, captions and reduced motion are enabled for this approach. |
| [Mixed load outside paid camp](Paid-camp-high-load.mp4) | Watch the bank disappear on the third real strike, then the moving character avoid two lunges. Gold, white and red cues, gathered cargo and existing supplies remain distinguishable in the field and HUD. |
| [Landscape at 1×](Normal-landscape.mp4) | The oscillating axe contacts, wolf approach, damage flash, depletion and transfer show the same activity at the normal gameplay framing. |

The exact runtime is `dc44fa812697ed3dce3eb306e75b2f61e3b0fcc1`, tree `764fc7f7532b82243a902e2e4295d30037aa8a67`, scene `res://field_opening.tscn`. The runner compared the 875 available tracked files against Git before capture and after each run. The content ledger lists 101 files from other previews, tests and project documentation omitted from the reduced checkout. [Source ledger](source.json)

Each fixture starts with one live wolf and the lead placed near the actual starter quarry. Normal touch movement, the normal action director, physical impacts, damage, depletion and item collection then proceed in game. The paid case also stages the unlocked storehouse and 42 carried units through the inventory system. These scenarios are controlled encounters rather than a full saved-game progression replay. The films contain no audio. [Per-route checks](Route-verification.json)

The fold film centers the original window rasters on a constant matte with no resampling. It contains 49 direct gameplay readbacks, presented at 15 fps, from the 60 Hz run. At each resize the harness lets the new window layout settle over two process frames. The static-layout films each contain 75 consecutive 15 fps samples. This was a software OpenGL capture on X11; the safe margins are those reported by the desktop game window. [Resize and pointer checks](Fold-verification.json)

## Six static layout fixtures and save continuity

The 14 state plates show ordinary movement and the app pause on each of the six original named fixtures, plus a seventh 1920×1080 control. The historical matrix declares both named phone cases as 2400×1080, which is 20:9. The extra control supplies an actual 16:9 phone view. The tablet and foldable rasters are 2560×1600, 2732×2048, 2520×1080 and 2208×1768. All 14 readbacks were hashed at native size before downsampling the delivery JPEGs to 900 pixels wide.

On every case a held primary touch was released by the production pause callback, the resumed app accepted a new touch, and a separate save reader reopened the written profile and matched the stored and carried balances, purchase ledger, receipt history and revision. The moving lead, active wolf, status, contextual action and joystick remained readable. In the 4:3 tablet and inner foldable views the compass overlaps the near edge of the secondary quarry while the active wolf remains clear. The rock silhouette and axe remain identifiable. OS hinge and notch insets and hardware performance remain unverified on the X11 display. [Moving views](Static-layouts/All-static-moving.jpg) · [Moving and paused evidence](Static-layouts/Static-device-coverage.json) · [Original fixture identities](Static-layouts/Device-fixture.json)

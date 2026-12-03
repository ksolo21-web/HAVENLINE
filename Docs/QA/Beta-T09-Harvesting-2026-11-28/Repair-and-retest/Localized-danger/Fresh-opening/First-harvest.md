# First harvest with one orbiting axe

The player enters on a fresh save, walks to the starting tree, gathers wood and remains close enough to see the same tree grow back. The normal encounter also brings a wolf into the clearing. The controller sends only ordinary touchscreen movement. It leaves the inventory, world and actor positions under game control.

[Watch the continuous opening](First-harvest.mp4) · [View the ordinary inputs](Viewport-input.json) · [Check source and timing](Opening-readback.json)

| Gameplay view | Physics tick | Native frame |
|---|---:|---:|
| [Fresh world](01-Fresh-world.jpg) | 0 | 6 |
| [Axe contact](02-Axe-contact.jpg) | 21 | 17 |
| [Falling](03-Falling.jpg) | 145 | 79 |
| [Cleared site](04-Cleared-site.jpg) | 186 | 99 |
| [Wood in pack](05-Wood-in-pack.jpg) | 203 | 108 |
| [Regrown](06-Regrown.jpg) | 486 | 249 |

The pack shows 30 wood when three bundles land. Each wood bundle represents 10 wood on the HUD. The cleared tree returns after 300 physics ticks, exactly five seconds. The player can continue moving and gathering during that interval.

The MP4 is a viewing copy of the native AVI. The input, event and frame receipts identify the original action sequence. Matching against a video reference and the specialist scores are recorded separately.

[Tree near the end of the fall](Late-fall.jpg) from native frame 94 shows the later part of the same tipping motion.

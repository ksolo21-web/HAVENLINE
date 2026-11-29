# Following a harvest through danger and delivery

The [active gameplay revision](https://github.com/ksolo21-web/HAVENLINE/commit/e5c35e7016299fb186a90b8b63fde63acfd25a30) moves the camp compass on the same frame as a threat changes the objective card. At the first real wolf attack the old compass covered the bottom 23 logical pixels of the objective. The new placement clears the card. [Before](Interrupted-compass-before.jpg) · [After, native Fold at 2×](Fold/Pinched-left/01b-Active-attack.jpg)

All three Fold runs and the 360×640 phone run sampled 792 consecutive gameplay intervals apiece. The 1080×2400 phone recorded 1,236 intervals on the separate eastern path. The visible compass and objective had zero intersections across those 4,404 intervals. The Fold tests used enlarged text and both joystick positions. The movable right thumb can cover the distant tip of a wolf’s hind paw. These were desktop Godot captures at the listed phone resolutions. [Fold geometry](Fold/Pinched-right/HUD-geometry.json) · [Small phone](small-phone/HUD-geometry.json) · [Eastern phone](phone-east/HUD-geometry.json)

| Moment | Native gameplay image |
| --- | --- |
| The player lands a real pickup. The hero panel shows the earned quantity while the inventory rail shows the total. | [Pack arrival](Fold/Pinched-left/02a-Landed-pickup.jpg) |
| The player keeps gathering near the wolf. The optional hint stays in the existing header. | [At axe contact](Fold/Pinched-right/02b-Choice-at-real-contact.jpg) |
| The player returns through the gate. The orbit stops as the carried cargo enters camp. | [Camp crossing](Fold/Pinched-left/06-Entered-camp.jpg) |
| Wood reaches a shelf with 14 transfer packets still airborne. | [Unloading](Fold/Pinched-left/06b-Shelves-filling.jpg) |
| All 270 wood and 60 stone have arrived. The carried and airborne quantities reach zero. | [Delivered](Fold/Pinched-left/06c-Shelves-delivered.jpg) |

The focused gameplay checks exercised a missing shelf anchor, leaving during unloading, re-entering as an older packet landed, pickup feedback, gate crossings and same-frame compass relocation. [33 checks](Component-checks.log) · [979-file binding](Source-binding.json)

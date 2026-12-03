# Optional Character 1 companion

The paid companion now checks the soles against the snow while stopping for a swing. The solver fits the hips and the two real tool grips after the sampled boots have been seated. The mesh identity check names the committed Character 1 mesh with its closed fleece cuff.

| Native measurement | Before | After | Existing limit |
| --- | ---: | ---: | ---: |
| Worst boot penetration while working | 13.749 mm | 0.726 mm | <4 mm |
| Largest axe grip error | 15.770 mm | 15.770 mm | ≤35 mm |
| Largest pick grip error | 0.002 mm | 0.002 mm | ≤35 mm |
| Pivot support height | 0.947 mm | 0.937 mm | <4 mm |
| Pivot support displacement | 0.286 mm | 0.281 mm | <15 mm |

The route buys the camp, rescues the worker, equips Character 1, and observes repeated chopping, mining, delivery, return travel, character switching and cold reload. Position measurements use the actual skinned outsole. [Native readings](Paid-companion-checks.json)

Both original repository test entry points passed against the complete 976-file project. Each received an independently marked writable profile. [Companion checks](qa_t06_companion.json) · [Player motion checks](qa_t06_character_motion.json)

The left view uses the ordinary field camera. The right view isolates the actual companion and carried tool against a grid placed at sole height. Both views show the same native simulation step. The two clips span phase 0 to 0.989. [Chopping](chop.mp4) · [Mining](mine.mp4)

Chopping touched the registered mesh of `survivor-work-pine` at simulation tick 218. The worker stood 0.73 m from the source center and 8.89 m from the nearest paid building footprint, center_hearth. The center of the resource stood 8.68 m from its nearest building. Two diagnostic marker centroids verified the ordinary camera registration within 0.46 pixels. The ordinary movement controller finished its witness approach 0.18 m from the requested point. [Actual contact frame](chop-event-gameplay.jpg)

Mining touched the registered mesh of `starter-stone` at simulation tick 7252. The worker stood 1.67 m from the source center and 9.33 m from the nearest paid building footprint, center_hearth. The center of the resource stood 10.98 m from its nearest building. Two diagnostic marker centroids verified the ordinary camera registration within 0.46 pixels. The ordinary movement controller finished its witness approach 0.16 m from the requested point. [Actual contact frame](mine-event-gameplay.jpg)

The native display server matched all 288 uploaded forearm, hand and foot transforms to the live skeleton within 0.000 mm and 0.056 degrees. Both 24-frame clips share the exact initial replay’s phases, physics ticks and skinned sole heights. The fully rendered take released decorative meshes during the asynchronous frame. Its separate matched headless pass recovered the complete depth-ray list at the identical source, tool collision and work phase. [Rendered joint verification](Rendered-skin.json) · [Matched depth rays](Site-ray-replay.json)

[Worksite rays, camera projections and observer routes](Site-events.json) · [Frame and sole samples](Frames.json) · [Superseded first capture](Superseded-camera/Readme.md)

# T11 offset shelter inspection approach

The first rendered shelter proof showed the actor over the entrance. This isolated geometry and actual field-control test keeps the shelter at (-3.5, 2.5) and selects a separate reachable **viewing spot**, not a new doorway, interaction buy plot, or collision treatment.

- Tested viewing spot (-1.260, 3.829), with a 22-cell route from the native paid camp's service origin. The old front approach still has its 38-cell route. The eight existing paid conveyor paths are preserved.
- A broad rectangular front-face marker stands in for the door region. In the original centerline view the player overlaps that marker by about 70 logical pixels at zoom 2×. With the new view, the player envelope and installed camera projection clear the marker by **41–55 logical pixels** across synthetic Cover/Inner and Standard/Large layouts at 2×.
- Ordinary field touch/keyboard input drives the short scene approach, exit, and re-entry. Expanded Inner still falls back to the ordinary camera instead of claiming a simultaneous fit. No price, balance, offer, save schema, shelter geometry or ordinary launch path changes.
- **75/75** headless checks independently repeated on the exact test, Git blob 911fa9c45836a49c61f2a03dde24a31dabad9b48. See [receipt](Doorway-clearance-receipt.json).

The method measures separation against a proxy fixed to the authored hut's front. It is not direct door-pixel segmentation, 3D entry clearance, or proof that the fence/trees don't cover the entrance. The next visual retest must use the in-engine pixels and a paid-camp profile, at normal zoom and 2×. Reference B 00:28–00:40 motivates readable routes and design separation; it doesn't provide this shelter geometry.

Reproduce with the disposable profile and exact GLB procedure in [the live camera rehearsal](Live-inspection.md), using `--script res://tests/qa_t11_shelter_doorway_clearance.gd`. The optional graphical screenshot flag is the same.

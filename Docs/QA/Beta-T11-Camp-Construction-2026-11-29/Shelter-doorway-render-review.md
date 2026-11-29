# T11 side viewing spot: independent early render retest

The same actual second-expansion Godot camp, same shelter, and same status-cue script were rendered at an alternate player spot. Only the player's camera focus start changes in the fixture, from the centered front approach to (-1.260, 3.829057), plus an assertion it remains inside the early camp. This is an isolated before/after view, not real entry through a physical shelter door.

- [Cover Standard comparison at 1.6×](T11-doorway-cover-comparison.jpg): the whole authored door, handle and stone threshold are visible with the player beside them. The roof is in frame. The open fence gate varies with actor position and is not a response to shelter construction.
- [Inner Large UI comparison at 1.6×](T11-doorway-inner-comparison.jpg): the doorway likewise clears the player, but the top badge and frame edge still obscure the ridge in ordinary camera mode. This is a remaining framing failure, not a reason to place the player back in front of the door.
- Each run was captured using the actual X11/Mesa software renderer. Ten early-camp frames in each layout; Cover rendered at 540×1260, Inner 728×656. Conditional checks passed **61/61 and 63/63** respectively. Source GLB unchanged. The enrolled QA test is qa_t11_cues_offset_visual.gd, Git blob df32c3feca01be6ef136264a4d5f17a96e9d55bf.
- The separate [actuated 2× geometry and controls](Doorway-clearance.md) test covers the native paid site's routes and compact camera but is not what generated these pictures. Retest the alternate approach and compact camera **together** with the status cue and visible full paid camp before awarding the current visual score.

Results support choosing the offset for the next review. They do not establish physical entry, universal GPU/Android behavior, full paid framing, actual material reveal, shift smoothness, or T11 approval.

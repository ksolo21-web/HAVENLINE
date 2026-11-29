# First rendered starter shelter review (early fixture)

[Five-state comparison image](T11-first-rendered-stages.jpg). These are aspect-matched **540×1260** frames from the actual Havenline Level 1 scene at 1×, Godot 4.7.2 X11 OpenGL Compatibility on Mesa llvmpipe. The captured scene uses the second-expansion fixture before the paid conveyor/machine buildout, with the exact documented starter asset and candidate site at (-3.5, 2.5). Two earlier paid-camp attempts at 1080×2520 and 540×1260 exited 137 before producing frames. No physical device, frame-pacing or exact paid-scene visual result was observed.

| Visible result | Independent review |
| --- | --- |
| Eligible / canceled | The site clears the authored hut. The animated front gate changes independently; that is not a shelter effect. |
| Preview / pending | Both are opaque versions of the same hull. Preview is a cool tint and pending is olive-gold. The difference relies on hue alone, and the HUD still reads “Build cooker.” This is not readable as a shelter-specific state change. |
| Completed | Original wood, blue roof, patches of snow and hardware read as authored shelter art at normal view. Character placement overlaps the doorway in projection; the near fence/tree interrupt its lower outline. Clearance to an exterior approach does not prove entry or visibility. |

**Disposition: needs revision.** Add a shelter-specific label and non-color cues for each stage, including reduced-motion and muted contexts. Test a position/view where the player and doorway separate without disrupting the active gate, then repeat at 2× with the real inspection controller and the full paid camp. Reference B 00:05.40–00:06.60 and 00:13.00–00:14.20 establish the legible offer / delivery / reveal order, not new colors, costs or collision.

Captured via tests/qa_t11_shelter_early_visual.gd, Git blob 7b00708036791297a8631b3c4269d3bd46b72bb4, adding --t11-capture-presentation in a marked disposable profile. This capture-only variant stopped after the second expansion and did not explicitly persist the early paid fixture; the run returned **1** for the missing save-file hash after producing all five frames. Treat it as visual evidence only. The separate three-process fixture checks the save and receipt boundaries. No 9.5/10 score is assigned.

## Saved-fix fixture retest

A second capture added an explicit verified fixture save before presentation and captured all five phases at both 1× and 1.6×. It passed **38/38** conditional engine and capture assertions; see the [second run receipt](T11-early-render-receipt.json) and the [installed shelter at 1.6×](T11-early-complete-1.6x.jpg). The current checked-in capture script is this second variant. Its initial board predecessor differs only by no explicit fixture-save call and a 1×-only capture loop. This rerun addresses the earlier missing save hash, not the visual findings or missing full-camp device capture.

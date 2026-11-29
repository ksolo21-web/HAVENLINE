# T11 starter shelter presentation rehearsal

This opt-in check boots the real `HavenlineLevel1/field_opening.tscn` in a marked disposable profile, builds the existing late-stage test fixture, recomputes the placement result, and imports the exact reviewed starter artwork at the candidate site. It tests the connection between an unpriced presentation phase and a simulated receipt. It is not a new buy plot or a change to the game scene, progression, player save, prices, durability, or live art catalogue.

| Boundary | Rehearsed result |
| --- | --- |
| Locked vs. eligible | Neither presents a shelter; locked refuses a preview and restoration without eligibility stays locked. |
| Preview and committing | Same authored shelter in place with distinct overlays. No receipt or reveal event exists yet and duplicate submit is rejected. |
| Invalid feedback | Cancel before receipt returns to eligible. Stale and rejected receipts cannot show installed art. |
| Accepted feedback | A matching in-memory witness restores original materials exactly once. Duplicate receipt, repeated commit, and a mismatched asset witness do not create another reveal. |
| Tier boundary | Reinforced cannot substitute the starter or a primitive when authored 3-D art is absent. |
| Native state | Beginning and ending inventory ledger, layout snapshot, and isolated native save-file bytes are equal. |

**Inputs:** [exact authored starter GLB](../../Design/CampShelter/2026-11-29/Havenline-T11-Starter-Shelter-Detail.glb), SHA-256 `78e8483453aabff0a2321a85bf27c00106268133cbc82642f993fb0259c17151`; [placement proof](Shelter-camera-fit.md); Reference B 00:05.40–00:06.60 for readable cost → material delivery → reveal and 00:13.00–00:14.20 for an observable upgrade change. The footage does not define the alternate cabin geometry, a new recipe, motion timings, or pre-commit overlay colors.

**Recorded run:** Godot 4.7.2 headless, `(-3.5, 2.5)` in the fixture with eight native paid conveyor routes, 28/28. See the [receipt](Shelter-presentation-receipt.json). The source file for this run has Git blob `38af99de88554acd2f64ebd13bd9a29325c8cf7a`. Visibility and material state are engine assertions, not rendered image or motion evidence. No normal player gestures were used to trigger this standalone test. The run has no visual score or performance/accessibility verdict.

## Reproduce

From the repository root, with the Level 1 import cache already built:

```sh
profile=$(mktemp -d /tmp/havenline-l1-v3-presentation-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
export XDG_CONFIG_HOME="$profile/xdg" XDG_CACHE_HOME="$profile/xdg" XDG_DATA_HOME="$profile/xdg"
godot4 --headless --fixed-fps 60 --path HavenlineLevel1 \
  --script res://tests/qa_t11_shelter_presentation.gd -- \
  "--l1-disposable-profile=$profile"
```

For a future capture on a rendering-capable workspace, run without `--headless` and add `--t11-capture-presentation` after the profile argument. That option requires a real display renderer and writes QA frames only inside the marked disposable profile. It samples eligible, preview, pending, canceled, and completed states at normal and increased zoom. Captures do not replace tests using the player's actual controls or a physical device.

Still open: wire the actual one-authority settlement commit once approved, use authored construction visuals and audio, test cold reopen and interruption after real commit, supply the reviewed reinforced variant, verify physical collision/route/entry, and earn independent visual and device checks on the integrated candidate.

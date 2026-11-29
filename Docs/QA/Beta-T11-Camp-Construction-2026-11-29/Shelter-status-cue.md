# T11 starter shelter status cue (presentation rehearsal only)

The early second-expansion shelter rehearsal uses the same SHA-verified authored model and renders the ordinary Level 1 scene. Its previous preview and pending phases changed only the tint and showed the unrelated cooker goal. The revised rehearsal adds a shelter-specific text card using the native objective card's paper, type, ink, and orange spine. The title is **STARTER SHELTER**. Placement preview, Build pending and Construction complete are explicit text states; the new node exposes the same phrase in its accessible name, with a polite live region. No animation, sound, timing, or tint is needed to read the phase.

Only this opted-in test suppresses the native objective panel and independently placed prompt and purchase-progress siblings. The suppression does not affect the resource row or native purchase state, and no gameplay file is modified. The card is not a button and does not intercept touch or keyboard movement. Its fixed width is measured from the longest status text. The test compares the full card and both label positions against the computed safe view, the authored shell's **actual mesh vertex envelope**, and the present HUD control rectangles. This is layout evidence, not a TalkBack test or graphic score.

The enabled quiet variant actually mutes the process Master audio bus and sets the native reduced-motion state. It still uses exactly the same text and accessibility semantics, then restores the prior mute flag before leaving. This is equivalence for the cue, not proof of authored SFX or final animation.

**Scope:** Still no live build, shelter purchase, price, recipe, asset substitution, OS fold, GPU performance, or accessibility approval. Geometry, test ledger, layout and native save checks are retained. Camera angle, player movement, physical shelter collision and entrance interaction are separate work.

**Executed:** 204/204 checks across standard and quiet Large UI Cover/Inner headless layouts. Both zooms passed non-overlap; the quiet and normal variants exposed the same phrases. See [exact-source receipt](Shelter-status-cue-receipt.json).

## Reproduce the headless layout assertions

From the repository root with the Level 1 import cache built:

```sh
p=$(mktemp -d /tmp/havenline-l1-v3-cues-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
export XDG_CONFIG_HOME="$p/xdg/config" XDG_CACHE_HOME="$p/xdg/cache" XDG_DATA_HOME="$p/xdg/data"
godot4 --headless --fixed-fps 60 --path HavenlineLevel1 \
  --script res://tests/qa_t11_shelter_cues_visual.gd -- \
  "--l1-disposable-profile=$p" --t11-cue-layout-matrix
```

Use a fresh marked profile for each run. Add `--t11-cues-inner` for logical Inner layout, and `--t11-cues-large-ui --t11-cues-reduced-muted` for the accessible variant. To collect pixels, use a rendering-capable Godot instance without `--headless` and add `--t11-capture-presentation` after the profile argument.

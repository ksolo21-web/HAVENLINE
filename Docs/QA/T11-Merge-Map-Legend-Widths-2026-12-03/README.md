# Proposed T11 merge: map legend width

Component test of the [exact merge layout sequence](https://github.com/ksolo21-web/HAVENLINE/blob/5b05f3c58eff08c098fa0849c4b7849f1d84fb24/HavenlineLevel1/field_world_map.gd#L173-L206) at 12 logical widths, Godot 4.7.2 headless with the same bundled Barlow Semi Condensed font and environment fallback glyphs. Run `bash verify.sh /path/to/HavenlineLevel1/assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf` using the pinned merge checkout. The font is hash-checked, not duplicated.

- 260, 280, 300 and 320 logical px: the 54 px compact band grows to 85–86 px, encroaching 28–29 px into the calculated map area.
- 340–739 sampled px: the actual label height is 56 px, leaving 1 px clearance. At and above 760 sampled px, clearance is 3 px.
- Candidate scratch variant anchors the map below the actual label box, retaining a 3 px gap at all 12 widths. Closed-map layout left the label unchanged in all cases.

These are actual Label measurements, not screenshots or evidence of physical Fold7 overlap. Need an integrated map run at supported logical widths, including safe area, font settings, folding, minimum height of the map pane and Camp Move input. No production files or workflows modified.

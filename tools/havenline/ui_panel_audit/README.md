# Samsung panel audit

Run after the normal LFS, hydration and import steps with Godot 4.7.2, Python, Pillow, Mesa and Xvfb.

    python3 tools/havenline/ui_panel_audit/run.py --quick --out /tmp/panels
    python3 tools/havenline/ui_panel_audit/run.py --out /tmp/all-panels
    python3 -m unittest discover -s tools/havenline/ui_panel_audit

Use --screen flip7_cover for one cell or --native-png for full resolution. Default evidence is scaled to 360 pixels wide after measurements at native resolution. Use --report-only with the original selection to recompute summary.md, measurements.json and the sheets directory. Preserve the whole folder for working screenshot links.

The temporary project links the imported game and read-only four_screen_layout probe. A disposable L10 save drives the shipping scene with physics stopped. World rendering is suppressed behind panels. The reward adapter presents fixed grant labels in the real HUD, without charging or recording any claim. This isolates layout from ceremony timing. The registry dispatches dock tabs, workshop kinds, Missions page indices and reward states. Add a kind and one inspect_page adapter for another screen. Never submit account actions.

Control IDs are child indices relative to the panel. Checks use projected window pixels, ancestor scroll clipping, complete touch boxes at the larger reference density, 48 dp minimum and 52 dp guidance. Vertical scroll checks seek the end and restore position. Bounds compare font metrics to available size. The hinge check includes the full text box, so verify actual glyph placement in the image. Contrast uses nearest flat theme fill over the solid palette and WCAG luminance, with 4.5 and 3 thresholds. Review gradients and 3D backgrounds visually. The probe does not OCR custom drawing, verify physical taps, or assert Android insets. A reachable exit means a visible enabled dismissal or recovery action. Review findings separately from capture errors.

Future CI could shard --screen on the existing Linux suite image and archive the output folders. A nonzero result means capture or reporting failed. Findings remain available for triage without modifying shipping gates.

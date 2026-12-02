# Camp Move obscures player damage feedback when audio is muted

Tested on [PR #117's proposed merge](https://github.com/ksolo21-web/HAVENLINE/commit/5b05f3c58eff08c098fa0849c4b7849f1d84fb24), game tree `82afbc7218009de0909d50aee6d55bda24ace4ae`, Godot 4.7.2. No production edit or formal approval.

Two isolated launches, 12 witness checks:

| Observation | Gameplay HUD | Camp Move |
|---|---|---|
| Native one-point damage, recorded once | 30 → 29 HP | 30 → 29 HP |
| "You took damage" caption, correctly populated | Visible | Hidden |
| Numeric damage cue and accessibility label, correctly populated | Visible | Hidden |
| World-space damage origin in current camera frustum | Outside | Outside |
| Master audio / reduced-motion flash | Muted / off | Muted / off |

The test stages an owned camp and places the player outside the camp, pauses autonomous updates for determinism, then invokes the real damage handler with the settings above. Camp Move remains open and responsive. The proof isolates the damage feedback path, not enemy encounter frequency, physical TalkBack or rendered-device readability. The conditional loss of visible feedback is present even before #130 removes the normal gameplay damage caption. It is separate from the raid-warning-only overlay.

Recommended test target: show a clear accessible damage cue while the player is in Camp Move, either by routing the cue to the visible modal without hiding a raid warning, or by closing Camp Move safely and cancelling any pending Place gesture when hit. Choose the interaction before integrating. In both paths retain ordinary damage timing, no double cue, no accidental placement, and verify real cover/inner screens with captions enabled and audio muted.

To reproduce, copy `probe.gd` to `HavenlineLevel1/tests/qa_camp_move_hurt.gd` in an imported disposable checkout of the pinned merge. Use `--headless --fixed-fps 60 --audio-driver Dummy --path HavenlineLevel1 --script res://tests/qa_camp_move_hurt.gd -- --l1-disposable-profile=<profile> --t11-place-write`; repeat in a fresh private profile with `--damage-in-camp-move`. As with other native witnesses, use an isolated one-component `/tmp/havenline-l1-v3-...` directory, XDG isolation, and a marker file `L1-DISPOSABLE` containing `HAVENLINE-ALFRED-V3-DISPOSABLE` and a newline.

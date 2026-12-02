# T11: gate repair is not reachable by Tab on the current candidate

Exact untouched PR #117 source: `2d0dc4932bfaf3694cb1fc43d467539c094297b3`. Godot 4.7.2, headless, fixed 60 FPS, disposable profile. Run `bash run.sh /path/to/imported/HavenlineLevel1`.

With two damaged gates and enough materials to repair either, the actor stands at the east gate. The visible Repair button is enabled. Twenty-four Tab presses do not focus it; Enter and Space leave the gate damaged and do not debit materials. A touch on that same button repairs only the east gate, charges 1 wood and 1 stone, and a fresh process restores exactly that result. **7/7 assertions reproduced this gap and the touch control.**

The source sets `repair.focus_mode = Control.FOCUS_NONE` in `field_raid_notice.gd`. This does not establish whether TalkBack, Switch Access, or an Android hardware keyboard works on a physical device; none was tested. A repair input change should bind the selected target and quoted price for the whole interaction, not just add a focus stop that can activate after the target changes. This is evidence only; no game, PR, or workflow files were changed.

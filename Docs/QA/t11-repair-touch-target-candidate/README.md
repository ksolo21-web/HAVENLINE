# T11 repair touch target binding

Evidence-only candidate on GitHub's #117 proposed merge 5b05f3c58eff08c098fa0849c4b7849f1d84fb24, Godot 4.7.2. The prior witness showed the same-priced south gate could be repaired by a touch beginning on the east gate. This disposable candidate binds touch-down to the native target ID and invalidates it when the visible target changes or stops being repairable. It consumes the stale release instead of passing it through to gameplay. A fresh touch remains necessary on the new target.

12/12 assertions in four disposable launches. Retarget scenario: the original touch spends nothing and repairs neither gate, fresh touch repairs south once, cold reopen preserves only south repair and one debit. Control: no retarget, east repair succeeds once and survives cold reopen. Apply candidate.patch to a disposable checkout of the pinned base and use bash run.sh <imported-game> --retarget, then bash run.sh <imported-game> for control. Positions and damage were staged; not a physical-device or gesture certification.

This is limited to the explicit touch capture. Keyboard focus, GUI activation, TalkBack, final review, and replacement policy are separate. No engine files or PR branches changed; not shipping or approved.

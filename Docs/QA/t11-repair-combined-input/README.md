# Combined T11 repair control qualification

Disposable overlay of #117 proposed merge 5b05f3c58eff08c098fa0849c4b7849f1d84fb24. Godot 4.7.2. Combining keyboard reachability and touch target binding exposed a keyboard-only edge: Enter down on east, contextual prompt switches south, Enter up pays south. combined-before.log records that failure. The final combined candidate releases keyboard focus when the repair target changes or becomes unavailable, before the older release can activate it. It does not change the held-touch guard.

25/25 passed across three serial write/read pairs on the combined overlay: 8 keyboard retarget/cold, 10 ordinary keyboard/touch, 7 touch retarget/cold. In retarget, old Enter release does nothing, fresh Tab+Enter repairs south once, restart keeps only south receipt. The source-backed diagnostic uses fixture-staged damage and location. This is not TalkBack, physical keyboard, visual, or independent sign-off. It does not ship.

Apply candidate.patch on a disposable checkout of the pinned base, import Godot, and run bash run.sh <imported game>. Ordinary keyboard and touch regression sources are in evidence commits 49f84fcd and 540844c6. Run sequentially with separate profiles; one concurrent probe batch hit an engine abort and was not counted. No PR, production, or protected source changes.

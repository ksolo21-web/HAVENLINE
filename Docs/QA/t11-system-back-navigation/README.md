# T11: system Back during held Camp Move placement

Pinned proposed PR #117 merge 5b05f3c58eff08c098fa0849c4b7849f1d84fb24. On Godot 4.7.2 headless, injecting the engine's `NOTIFICATION_WM_GO_BACK_REQUEST` into the field closes an open World Map but leaves Camp Move open and a held Place touch armed. Releasing that touch moves the cooker with no added payment. A separate process reopens with the moved cooker and exactly one existing build receipt. Escape closes Camp Move as a control. 8/8 witness checks.

This directly exercises the engine notification, not Android's physical or predictive Back gesture. It does not prove the OS dispatch order or whether subsequent focus loss would disarm the pointer. Keep a physical signed-build test with both gesture and button navigation in the device handoff. Candidate acceptance: Back closes the current Camp Move panel, discards a pending placement, and cannot debit or move anything on stale release; intentional placement still saves exactly once. No protected game files, PR, or workflow changes.

Adjacent probe extends the existing native placement suite. Run write and read in separate Godot processes using a fresh disposable profile.

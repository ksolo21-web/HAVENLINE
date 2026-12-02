# Gate repair retarget under two normal touch inputs

PR #117 `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, unmodified Level 1 game source. Desktop Godot headless, separate disposable profiles. Both gates are damaged one HP and have the same displayed legacy bill (one wood/one stone). Ownership, supplies, equal damage, and initial position by the east gate are staged.

The adverse route holds touch index 9 over east Repair, then uses independent touch index 0 on the game movement surface to walk through the camp to south Repair. Only the initial fixture sets actor coordinates. It releases the movement finger, then the original repair finger in its original HUD rectangle. The south gate heals, east stays damaged, and one debit persists after cold reopen. Control without walking repairs east instead. Fifteen assertions across four processes (8 adverse, 7 control). This confirms reachability through engine touch input, not an Android-device run.

Reproduce via `bash run.sh /path/to/imported/HavenlineLevel1 --retarget` and without the flag. No production repair or raid code modified; retain prior recommendation to capture and revalidate the target ID and bill on release.

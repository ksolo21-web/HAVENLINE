# Contextual repair keyboard candidate

Evidence only on proposed #117 merge 5b05f3c58eff08c098fa0849c4b7849f1d84fb24. Godot 4.7.2, disposable native profile. Merely setting Focus All did not give the unfocused viewport a Tab entry point; explicit focus proved built-in Enter worked. The candidate adds a plain unhandled Tab fallback only when no control has focus and the repair action is visible and funded. It does not override other focused controls or touch handling.

10/10 assertions on the final candidate across two processes: disabled repair did not take Tab or charge, Tab reached funded repair, Enter repaired the east gate once, another Enter did not charge, touch repaired the south gate once, and cold load retained both repairs and debits. test.log and explicit.log are diagnostics from intermediate versions; tab.log is final. Apply candidate.patch on the pinned base and run bash run.sh <imported game path>. Shutdown can emit ObjectDB warnings.

No change to executable repository files, PR #117, repair prices or repair policy. Physical keyboard/TalkBack, independent review, and repair-target binding if the player moves between press and release are separate open gates.

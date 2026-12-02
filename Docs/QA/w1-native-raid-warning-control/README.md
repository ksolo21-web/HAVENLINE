# Native raid warning control for the T85 simulator timing finding

Exact unmodified PR #117 head `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, Godot 4.7.2 headless, two disposable process launches. Run `bash run.sh /path/to/imported/HavenlineLevel1`.

The fixture stages a paid watchtower and eligible camp, moves the player away and advances the native raid wave by active simulation seconds. The camp enters warning with a full 300 seconds. Direct damage calls to the east gate and cooker are rejected during warning; after 299 seconds there is still no damage or repair bill and no attack has started. A separate process reopens with exactly one second remaining and all HP intact. Advancing the last second launches three first-raid members; the previously gated damage API now damages the selected south gate, creating its repair quote.

**7/7 assertions passed.** This native control does not reproduce the T85 economy simulator's early state mutation. It is an accelerated current-build Camp Move fixture, not a Level 11 loader, natural player route, physical-device test or full-length raid playthrough. No game, PR or workflow changes.

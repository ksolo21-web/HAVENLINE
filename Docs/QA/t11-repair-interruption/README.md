# Gate repair: interruption and deliberate retry controls

Exact PR #117 Level 1 runtime `2d0dc4932bfaf3694cb1fc43d467539c094297b3`. The wrong-gate two-finger case stays open (see `t11-repair-touch-joystick`). These controls do not claim to fix or retest that defect.

With the east gate repair finger held, an actual canceled touch or application-pause notification clears capture. Releasing the original finger spends nothing and leaves both damaged gates alone. A fresh tap on the east gate repairs it once, charges one wood and one stone, and persists the result after restarting. Both profiles passed 8 assertions (16 total). Prior ownership, damage and carried materials were staged; input events were sent to the game viewport. Headless only, not device lifecycle certification.

Run `bash run.sh /path/to/imported/HavenlineLevel1` and repeat with `--pause`. Future quote/target provenance changes need to retain both controls. No protected source, data, PR or workflow changed.

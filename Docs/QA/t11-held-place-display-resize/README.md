# T11 Camp Move: a display resize cancels held Place

On exact PR #117 head `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, press Place for a paid cooker in a 1080 × 2520 window, switch to a 1968 × 2184 window without injecting an application pause or touch cancellation, and send the original pointer up on the newly positioned button. The resize changed the effective canvas from 720 × 1680 to 720 × 799 and disarmed the pointer. The stale release left the cooker in place. A new preview and touch moved it once; a separate process reopened it at the new position with its single existing construction receipt.

**8/8 assertions passed**, Godot 4.7.2 headless, disposable profile. Run `bash run.sh /path/to/imported/HavenlineLevel1`. No runtime code changed. This isolates the viewport resize path and does not certify Android's fold lifecycle, physical touch delivery, rendering, or TalkBack.

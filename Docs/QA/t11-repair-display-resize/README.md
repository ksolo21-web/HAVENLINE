# Display resize clears a held gate repair

Exact PR #117 `2d0dc4932bfaf3694cb1fc43d467539c094297b3`; Godot 4.7.2 headless. Run `bash run.sh /path/to/imported/HavenlineLevel1`.

Hold east-gate Repair at 1080 × 2520. Resize to 1968 × 2184 without injecting a pause or touch cancellation. Position the fixture at a different damaged gate with an identical price. Releasing the old pointer on the currently enabled Repair button repairs neither gate and spends nothing. Retapping repairs only the south gate and charges 1 wood and 1 stone. A cold reopen preserves the one charge and the east gate remains damaged.

**9/9 checks passed.** This covers resize as an interruption control. It does not close the separately reproduced retarget-without-resize defect, which can spend on the wrong gate, or certify a physical fold. No game code or PR files changed.

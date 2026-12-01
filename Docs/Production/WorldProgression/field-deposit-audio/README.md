# Native mixed depot delivery: footstep and deposit cue timing

Field evidence for F1/F9/F11. Engine tested: PR #117 at 2d0dc4932bfaf3694cb1fc43d467539c094297b3, game tree 98452ed03810338e1c18132a50ea97e09cb99bc2, Godot 4.7.2 ed1daf0bf. This extends the earlier transfer-credit test by observing the real Field Audio `cue_started` signal, not just gameplay event names. Fixtures pay prerequisite plots and stock the pack, then the ordinary joystick enters the stockhouse. The probe does not call the cue emitter or invoke a deposit manually.

- **64 pieces (32 wood and 32 stone):** 64 native landing events and 14 deposit cue starts (7 of each material) over the .717-second landing window. The final cue starts about .034 simulated seconds before the final landing, consistent with intentionally rate-limited per-material cues.
- **128 pieces (64 + 64):** 12 packet landings, 8 cue starts (4 of each) over four arrival beats .20 seconds apart, from the first arrival through the last. Each cue in both runs matched a same-tick landing of its own material. All six footstep cues in each audible run matched actual movement events.
- **Muted 128 control:** gameplay continued to register footsteps and accept and bank all 128 pieces, but neither deposit nor footstep cues started.

The game runs headless with Godot's dummy audio device. These are sound-start signals synchronized to the simulation, not speaker latency, audio capture, subjective listening or reference fidelity. This does not establish how the effects mix with music or read on a phone. No changes to runtime or PR.

Reproduce after importing the exact game tree: `bash run.sh /path/to/HavenlineLevel1`. The runner gives each case a separate disposable profile and retains the logs beside the script.

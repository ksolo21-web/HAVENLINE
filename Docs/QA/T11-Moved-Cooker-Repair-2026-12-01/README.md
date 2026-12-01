# T11: Repair cues after a damaged building is moved

Integration evidence on the exact `HavenlineLevel1` game tree (`98452ed03810338e1c18132a50ea97e09cb99bc2`) in PR #117 commit `2d0dc4932bfaf3694cb1fc43d467539c094297b3`. The imported local checkout points at `461084002b78869c1d655f056ad278adc9cdf652`, whose game tree is identical. No runtime files or PR settings were edited.

Run `bash run.sh /path/to/imported/HavenlineLevel1` with Godot 4.7.2. It creates a disposable game profile and restarts in a separate process. Predecessors and the cooker purchase are staged; the probe uses real raid damage and Camp Move relocation. A first legal placement gives the fixture space to make a second legal move while keeping the same repair target selected. It tests visuals by scene-node coordinates and visibility, not by screenshots.

## Finding

After the paid cooker takes 9 damage and is moved again, the eligible repair position moves from X/Z (4.75, 5.15) to (3.75, 2.40). The already-visible repair plot and damage marker stay at the former location even when the player approaches the new position and after 30 physics ticks. The old position cannot take payment; the new position is eligible. This is an in-session presentation mismatch, not a second receipt or a dropped damage state.

On next cold start the cooker retains 19 HP and no repair spend. Both cues reconstruct at the correct new positions. The 11 scoped assertions passed across two launches; this is not a passing visual gate. Godot emitted an ObjectDB cleanup warning on the first launch. See `probe.log` for observations and passing controls.

## Handoff acceptance

After a successful durable move, reposition both the existing repair pad and damage marker against the committed location even when the target ID is unchanged; do not reissue the bill, spend stock, or reset hit points. On canceled or failed moves, leave cues at the last committed layout. Verify same-frame visual and input synchronization, an unmodified cold restart, and a second move while the repair cue is visible. Any protected raid-code change should remain with that source owner.

# Camp Move: shared-track visual handoff prototype

The native saw move relocates one real wood cargo about 29.6 cm in the first resumed frame. The original cargo coordinate is exactly on a unique segment of the rebuilt belt, 2.580 m along that route, while the native simulation initially samples 2.284 m. This explains the backward presentation jump in the measured route.

The detached prototype samples that same shared track at the old coordinate until the authoritative conveyor catches up, then rejoins the actual position. This is calculated alongside the unmodified native game, **not applied to the cargo node**. Over 12 resumed ticks, the calculated first displacement was zero, the largest step was 6.0 cm (ordinary belt speed), and the position reunited with the actual node without a change to its in-flight receipt. 21 checks on the measured fixture include off-track, excessive-offset and ambiguous-intersection rejection and a synthetic unambiguous shared segment. Moving ahead of the actual belt or through camp geometry is never required by the tested hold path.

For integration, discard cosmetic state when the lane cargo changes, its route changes again, the order reaches its destination, or the scene reloads. Review the affected path at normal camera with the modal transition and the contact/arrival cue; fall back to a safe route-drain policy if the coordinate is not uniquely shared. There is no gameplay, save, physical-device or clip approval. This does not change PR #117 or any shipping file.

## Reproduce

On the staged Camp Move engine `cd112f33c266206a6035a2177eb1d6cf18687bdf` with imported assets and Godot 4.7.2 `ed1daf0bf`, create a fresh disposable profile and isolate XDG directories. Run both scripts from this same folder (the probe preloads the adjacent helper).

```sh
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
godot --headless --path HavenlineLevel1 --fixed-fps 60 \
  --script "$PWD/Docs/Production/T11/camp-move-shared-track/probe.gd" \
  -- --t11-place-write --l1-disposable-profile="$p"
```

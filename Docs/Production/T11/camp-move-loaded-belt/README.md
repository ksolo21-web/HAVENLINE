# Camp Move: paid saw relocation during a real belt load

Tested engine candidate `cd112f33c266206a6035a2177eb1d6cf18687bdf`, Godot 4.7.2 official `ed1daf0bf`. No runtime changes in this evidence commit. This extends, rather than repeats, the previous stockhouse flight test: the cargo is already on a live conveyor (not an in-air Carry flight), the moved station is the paid saw, and the native output is one banked plank.

The fixture pays normal prerequisites, saw and supply belts and records one wood in stock. Real belts claim that wood; the test waits until it travels 33.32% of the old route. It then uses the native Camp Move keyboard selection, map tap and releasing touch to move the saw. The confirmation cannot relocate component geometry or advance simulated belt progress while the native save is unsettled.

- **Success (10 live + 2 cold):** saw moves from approximately (-7.55, -6.85) to (-6.5, -6.75). The new path reaches the new real input. The original load becomes exactly one banked plank, no spare raw, no repeated payment. Fresh field process reads the moved saw and one plank.
- **Save lock (9 live + 2 cold):** unchanged journal bytes, old saw, exact old cargo fraction. New field process still sees that one unprocessed load at the same belt fraction and the old saw.

This checks logic and saved state, not the visual motion of the reroute, multiple simultaneous items, device FPS, or review approval. It does not change PR #117. A cold resume from a *successful* moved-but-still-in-flight checkpoint is separate from the completed success and the fault path.

## Reproduce

Import the exact candidate project, use a fresh /tmp/havenline-l1-v3-XXXXXX profile for each mode with a regular L1-DISPOSABLE file containing HAVENLINE-ALFRED-V3-DISPOSABLE and a newline, and set isolated XDG cache/data/config directories. From the repo root, use one profile for both phases in each mode (`success` and `fault`).

```sh
for step in write read; do
  godot --headless --fixed-fps 60 --path HavenlineLevel1 \
    --script "$PWD/Docs/Production/T11/camp-move-loaded-belt/probe.gd" \
    -- --t11-place-$step --l1-disposable-profile="$PROFILE" --$MODE || exit $?
done
```

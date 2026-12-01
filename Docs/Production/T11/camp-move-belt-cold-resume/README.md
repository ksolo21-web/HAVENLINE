# Camp Move: restart after moving a saw with wood still on its conveyor

Evidence only, against Camp Move engine candidate `cd112f33c266206a6035a2177eb1d6cf18687bdf` (Godot 4.7.2 `ed1daf0bf`, fixed 60 simulation FPS). This is the successful mid-route restart not covered by the completed-delivery and competing-lock cases.

1. Through the actual Camp Move modal, relocate a paid saw from (-7.55, -6.85) to (-6.5, -6.75) with exactly one timber 33.3199% along its route. End the first process immediately after the native commit acknowledgment, before resuming the conveyor. The saw has moved; the timber remains in flight.
2. A fresh process loads the moved saw, the same timber fraction and updated destination. Let the belt and saw run. Exactly one plank reaches output storage, with no timber left in transit/storage/hopper, no duplicate construction receipt and no repeat delivery while the belt kept running.
3. A third process restores the single plank and does not reintroduce timber.

17 assertions: 10 at move, 5 at resume, 2 at final reopen. This covers one loaded lane and one move, not visual continuity, physical FPS or independent approval. Input port changes with placement acknowledgment; conveyor route recomputation is observed by the fresh process, not required within the acknowledgment callback. No runtime files, PR #117 or save schema changed.

## Reproduce

Import the staged engine project first; isolate XDG cache/data/config and use a new disposable profile across all three processes. Do not use a player's save.

```sh
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
probe="$PWD/Docs/Production/T11/camp-move-belt-cold-resume/probe.gd"
for phase in write resume final; do
  step=read
  if [ "$phase" = write ]; then step=write; fi
  godot --headless --path HavenlineLevel1 --fixed-fps 60 --script "$probe" \
    -- --t11-place-$step --l1-disposable-profile="$p" --"$phase" || exit $?
done
```

# World 1 entry supply: metal and slate on one trip

This is executable evidence for one prerequisite of draft #118 at `7a0f652c0e97229f71c8395ed9a401d083df94d5`. The W1-L21 draft aggregates 4 metal and 5 slate across three paid work orders; its other seven resource quantities are not tested here.

The native Godot test ran against the exact tracked game tree `98452ed03810338e1c18132a50ea97e09cb99bc2` from PR #117 head `2d0dc4932bfaf3694cb1fc43d467539c094297b3`. Godot 4.7.2 official `ed1daf0bf`, headless at 60 simulation steps/s. The fixture pays only for the hearth, first expansion, and first two storehouse tiers. Both mineral balances start at zero. All mining, pickup, return and storage use native movement/orbit/depot controls and one save. No truck, speed cheat, resource grant, teleport, or added offer. The test uses waypoints to steer; it is not a user playability or route-discoverability review.

| Resource | Required by draft | Collected, banked and cold-restored | Native source |
|---|---:|---:|---|
| Metal | 4 | 8 | `world1/4/-1/metal/0` |
| Slate | 5 | 7 | `world1/6/0/slate/0` |

Both types were carried simultaneously before either was banked, then deposited through the regular stockhouse. The route finished in 78.1–78.8 simulation seconds across two fresh runs, with the camp's paid offers unchanged. Read the live and cold logs, including each depletion, deposit and individual pickup receipt. **10/10 live checks and 2/2 checks in a fresh process.**

This proves a no-vehicle supply route in the current game, not that the route is reachable under actual L21 admission/retention rules. The L21 loader, work orders, rest of the bill, and balance/difficulty remain unverified. No game runtime, level data, pricing, workflow, or PR changes.

## Reproduce

Use an imported checkout of the exact game revision. Set isolated XDG cache, data and config directories. Prepare a fresh directory matching `/tmp/havenline-l1-v3-XXXXXX` with a sentinel file named `L1-DISPOSABLE` containing `HAVENLINE-ALFRED-V3-DISPOSABLE` followed by a newline. Run both stages against that same disposable profile:

```sh
for stage in write read; do
  godot --headless --fixed-fps 60 --path HavenlineLevel1 \
    --script "$PWD/Docs/Production/WorldProgression/2026-12-01-entry-supply-qa/l21-metal-slate/probe.gd" \
    -- --t11-place-$stage --l1-disposable-profile="$PROFILE" || exit $?
done
```

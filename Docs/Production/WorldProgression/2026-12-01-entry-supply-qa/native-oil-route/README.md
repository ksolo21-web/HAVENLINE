# World 1 fuel availability: on-foot oil-to-fuel route

- Runtime: HAVENLINE main-game working lineage, exact PR #117 source `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, tracked `HavenlineLevel1` tree `98452ed03810338e1c18132a50ea97e09cb99bc2`. Neither PR is changed by this report.
- Godot 4.7.2 stable `ed1daf0bf`, headless, fixed 60 simulation frames/s. Fresh disposable profile; staged only hearth, first expansion and Tier 1 storehouse purchases. No crude, fuel, coal, vehicle or relevant carried stock was seeded. There was no actor teleportation or direct oil injection.
- Synthetic screen-touch joystick from native spawn around the south and east outside walls to the actual well. Native pry contact thinned the well 10 → 9. One actual world drum landed, was collected, was carried back through the east gate and entered the normal depot receipt path. One crude refined into one loose fuel without a truck or coal; no plot or transaction charge. Full player HP remained 30. The run took 12.983 simulated seconds after prerequisite staging; not a player benchmark or physical-device measurement.
- Writer passed 8/8; fresh process passed 2/2. Exact crude ID `crude_oil-1`, one fuel batch, no residual crude or coal, and well stock 9 persisted. The `OIL` diagnostic prints sampled tip error after pickup, not error at the productive pry frame; extraction is proven by the native event, well depletion and actual world-drop receipt.
- This establishes an on-foot source path in the current Level 1 runtime. It does not establish the planned L11 geometry, coal supply, 3 fuel over multiple trips, equipment costs, progression loader, final refinery recipe, truck fuel/stranding policy, balance or Android behavior.

## Reproduce

In an imported checkout at the pinned runtime, set `game` to the absolute game directory and `script` to the absolute path of `native_oil_route.gd` from this evidence branch. The evidence script remains outside the project. Run both steps against the same new disposable profile, never an existing save:

```sh
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
for step in --t11-place-write --t11-place-read; do
  godot --headless --path "$game" --fixed-fps 60 --script "$script" -- "$step" "--l1-disposable-profile=$p" || break
done
```

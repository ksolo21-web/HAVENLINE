# T12 × T32: World 1 outcome draft

[See the revised opening order](WORLD1-SEQUENCE-REVIEW.md); this original draft is retained for row IDs and review history.

[50 proposed player outcomes](world1-outcomes.psv) cover the five approved planning bands:
camp, supply routes, trade and production, defense, resilient settlement. Each names a practical
player benefit and a reproducible gameplay witness. Numbers are **proposed local placements**,
not frozen unlocks/prices. Fourteen entries have a relevant native code path, not necessarily
the full authored behavior or an observed outcome. The other 36 are design proposals.
No candidate row is approved, activated, or connected to a live level counter.

The exact [10×50 plan](https://github.com/ksolo21-web/HAVENLINE/blob/1e04d0dee0367c0dcfbb222047de7b7ef6b6b0ee/Docs/Production/WorldProgression/2026-11-28-10x50/WORLD_PROGRESSION_CONTRACT.json)
does not freeze the exact unlock levels. Before approving placements, map real producer facts,
prerequisites and obtainable goods, then measure outcomes at normal camera and retain
save/reopen evidence. There is no inferred World 2 access after the World 1 milestone.

## Storehouse: each tier should earn its place

The existing starter already receives meat and fuel; its upgrade cannot claim to unlock them
for the first time. Reinforcement opens mineral storage. The internal advanced-tier key
`storage_meat` is a historical name. It is an upstream prerequisite for the supply-conveyor
and garage routes; it does not by itself prove new bays or throughput. Use stock and route
measurements, as well as visibly different meshes, to prove what an upgrade changes.

The included Godot probe runs on the unmodified native inventory and six dependency scripts
from exact prospective Codex source `ae0e4448426cdce04f08c7f90f8f4c0c0cd42c44` (not the T11
synthetic receipt overlay). **12/12 checks** cover typed intake, stage gates, snapshot
reconstruction and preconditions for the existing Continue operation. Copy
`native_t12_input_probe.gd` into the minimal project used by the
[exact native authority evidence](https://github.com/ksolo21-web/HAVENLINE/blob/9d6c98d99c4fefb93e2e59266f3c2626203d2043/Docs/QA/Beta-T11-Camp-Construction-2026-11-29/Forward-review-intake/T11-native-authority.md)
and run it headless. The probe writes no save and does not test physical packet rendering.

## Keep old Continue progress separate from new coordinates

Do not map the earned preview value, a present-day readiness boolean, and a new campaign
coordinate onto the same property. The existing application changes the preview state in
the same field. A newly eligible Continue requires the ordinary settlement receipts **plus**
the paid cooker, saw and drill; valid legacy previews may already have earned that state before
those purchases were required. The native restore code has a separate `legacy_level2` route.
This source reading does not replace recovery or migration proof.

For review with T14, stage three genuine disposable saves: ready before Continue;
newly earned preview after Continue; and a valid preview earned under the older rules without
the three later purchases. In each applicable case bind exact source, paid receipts and stock,
perform a legitimate spend, cold reopen and verify that no award is granted twice. Use an actual
older executable/build to author the legacy fixture or a provenance-bound prior save, not a
hand-edited save that merely flips the legacy flag. No old save should be promoted into a new
world/local coordinate until the approved mapping and reload/rollback test exist.

Source: [readiness](https://github.com/ksolo21-web/HAVENLINE/blob/ae0e4448426cdce04f08c7f90f8f4c0c0cd42c44/HavenlineLevel1/field_settlement.gd#L219-L227),
[restore rules](https://github.com/ksolo21-web/HAVENLINE/blob/ae0e4448426cdce04f08c7f90f8f4c0c0cd42c44/HavenlineLevel1/field_inventory.gd#L469-L502),
[prerequisites](https://github.com/ksolo21-web/HAVENLINE/blob/ae0e4448426cdce04f08c7f90f8f4c0c0cd42c44/HavenlineLevel1/field_progression.gd#L13-L31).

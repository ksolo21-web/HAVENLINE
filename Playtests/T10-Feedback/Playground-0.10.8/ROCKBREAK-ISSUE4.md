# 0.10.8 issue 4: rocks visibly break into stones again (Loom)

Branch `alfred/t10-0107-rockbreak-2026-11-30`, cut from `alfred/t10-0107-fixes-2026-11-30` at
`aac576ab20583c16106a55497b0b0cf39ce8d57a`, for Forge to merge. Not self-approved; Warden reviews.

## Root cause (visual regression, not yield)
* `mining_break.gd` (`DURATION .43`) shrank the four cut sections from t=.43, so they were full size for
  about 0.18 s, never reached the ground (`lift = .16 sin(PI t) - .24 t^2`) and were gone at 0.43 s. There was no dust.
* On foot, `_step_drops` makes a drop collectable the frame its 0.3 s arc lands, and `_make_drops` lands the
  six stones inside `PICKUP_RADIUS`, so they are vacuumed up at about 0.33 s.
* Truck (0.10.6 `show_blade_load`): every stone tweens from the bank centre straight into the bed in 0.31 s
  and never touches the ground; over `MAX_BLADE_LOAD_VISUALS` (9) or with reduced motion it is deleted.
* Not the cause: the fracture models. `resource_rock.gdc` (in the 0.10.7 delta) preloads `mining_break.gd`, which
  preloads all four `assets/mining_fracture/*.glb` and `working_face.gdshader`. A missing piece would fail the
  rock script and no rock would exist or yield. The APK itself was not readable from the box (401).

## Change
* `Source/mining_break.gd` (new overlay of `HavenlineLevel1/mining_break.gd`): the sections burst up and out, topple,
  land on the bank's ground plane, bounce, rest and sink: `DURATION .95`. One-shot `CPUParticles3D` puff (16),
  ground ring (14) and chips (8), 38 quads total for about 1.3 s, with shared unshaded billboard materials, so they
  are Compatibility-safe. They reuse the shipped `quarry_dust.png` (soft-loaded, with a code-made fallback). No new
  packaged asset. `warm_materials()` is there for `field_warmup.gd`.
* **Timing constant:** `mining_break.gd` `BROKEN_STONE_REST_SECONDS := .4`.
* `Source/field_lifecycle.gd` (new overlay of CO): `finish_harvest` tags each non-wood drop with `rest`.
* `Source/field_opening.gd` `_step_drops`: one line, so a drop is collectable after `0.3 + rest` instead of `0.3`.
* `Source/field_snow_truck.gd` `show_blade_load`: when `rest > 0`, it lands on `drop.at` (0.3 s arc), waits `rest`, then
  does the existing 0.31 s flight. The cargo credit is unchanged (same tick).
* `tests/test_rock_break.gd`: headless regression test.

Gameplay delta: on foot, stone, coal, metal and slate pickup from a broken rock waits 0.4 s longer. Nothing else changes.

## Packaging for the 0.10.8 delta
Add `mining_break.gdc` (it replaces an entry that exists in the base pack; `build_android.py` only restricts *additions*)
together with `field_lifecycle.gdc`, `field_opening.gdc` and `field_snow_truck.gdc`.

## Not done here
The machine-spawn build-up hook belongs in `field_opening.gd` `_finish_purchase(id)`, after `take_presentation(id)`, where the
`build` and `rise` events fire for `carry.receivers[id]`. Play it while the deferred `network.rebuild()` completes.

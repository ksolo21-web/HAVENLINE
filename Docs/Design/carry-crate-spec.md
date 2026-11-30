# Coat A carry crate — canonical spec

**For:** Loom (art), copy Alfred  
**Author:** Compass (design)  
**Date:** 30 Nov 2026, America/New_York  
**Updated:** 30 Nov 2026, America/New_York — Coat A crate top follows Loom's measured 1.565 m chin; 1.75 m survivor chin is measure-on-rig  
**Status:** Design decision. Doc only; no engine change in this work.  
**Scope:** The carry prop for Coat A / Character 1 renders, plus a post-0.10.8 list for Forge. This does not change the 0.10.8 implementation.

Facts below are cited as `path:line` on `alfred/t10-0107-fixes-2026-11-30` (`aac576ab`) unless a different branch is named. Mesh extents were measured from the committed `.glb` files (POSITION accessor AABB, node transforms applied). Those measurements are labeled as measurements. Design calls are labeled **Decision**.

---

## Decisions log (2026-11-30)

Kaleb, 2026-11-30: "i want Coat A, which is player 1 i think, to be taller. the survivors can be shorter."

**Decision, reading that as Alfred does:** the player (Coat A, Character 1) is **1.90 m**. Other survivors stay at **1.75 m**, the current `layout.json` `actor_height`. Coat A keeps its measured source height of **1.901645 m** and is **not** normalized by ×0.920257. This supersedes any earlier 1.75 m-for-all wording, including the 30 Nov note that all characters would share `actor_height`.

The repo today still scales the player to 1.75 m. Making the player 1.90 m is a post-0.10.8 change for Forge, listed in §7. Loom should render Coat A at 1.90 m now.

Alfred, 2026-11-30, building on Kaleb's quote above, confirmed two further decisions:

- **(a) Companions 2–4 use the survivor height of 1.75 m.** Only Coat A, the player, is 1.90 m. Compact skins 2–4 and companion motion (`field_player_wardrobe.gd:61`, `field_companion_motion.gd:24`) stay on the 1.75 m `actor_height` and must not follow the new player height.
- **(b) Door, lintel and soffit clearance for every walk-through opening is at least 2.0 m.** That covers the storehouse doors, the roof soffit and the collision, and T11 shelters. A 1.90 m player capsule (top about 1.935 m) must pass through with at least 2.0 m clear and no collision contact.

Compass, 2026-11-30, after Loom's measurement of Coat A's chin: Loom placed the crate per the earlier spec (×0.418848, top 1.30 m) on the 1.90 m Coat A and measured the real chin at **1.565 m**. The spec's **1.68 m** "chin" was scaled from a 1.55 m figure on the 1.75 m rig and lands on the nose tip. That 1.55 m figure was itself never measured on a survivor rig.

**Decision:** the crate's top height comes from the measured chin of each rig, not from a height ratio.

- Crate top = measured chin − 0.06 m. On Coat A that is **1.505 m**. With the crate height still 20.5 cm, the hold center is **1.40 m** (1.505 − 0.1025). The crate stays **40.0 × 20.5 × 29.5 cm** at ×0.418848.
- Pose: two hands with palms on the end walls at about the crate's mid-height, elbows bent, forearms roughly level, and the crate face at least 5 cm in front of the chest.
- **Pass** if the crate top is between chin − 0.10 m and chin − 0.03 m; no part of the crate covers the mouth or nose in the front and in-game camera views; and nothing intersects the coat or hands. On Coat A that window is **1.465–1.535 m**. **Fail** if the crate is left at the old **1.30 m** height — that is a belly carry, 26.5 cm below the measured Coat A chin, and outside the pass window.
- For 1.75 m survivors, the chin is **measure on rig**. No number is given here. `survivor_male_01.glb` was inspected: it is the unscaled hired-worker mesh (AABB height **1.50 m**), the face and hood share one primitive, and there is a Head bone but no jaw or chin landmark. A chin cannot be reliably read from that mesh, and it must not be scaled to 1.75 m. Companions 2–4 use different GLBs; measure those chins on their own rigs too.

---

## 1. Verdict

There is **no carry-crate scale in the repo**. Loom's ×0.199 is not one. It is the fitted **height** (0.19934 m, 19.9 cm) of the legacy rear wood bundle, misread as a scale factor and applied to `cargo_crate.glb`.

What the shipping game shows on Character 1 is a **back-mounted pack**, not a crate in the hands. A two-handed front `carry` clip exists, but no crate mesh is attached to it.

**Decision — two props, two jobs, crate size unchanged:**

| Job | Prop | Size (W × H × D) | Pose |
|---|---|---|---|
| Canonical traveling carry (0.10.7 playground and gameplay-accurate Coat A shots) | FieldPack frame `res://assets/field_pack/carry_frame.glb` | Frame after the authored scale: **65.4 × 50.8 × 75.6 cm**, on the back | Back-mounted. Not two-handed. Pack transforms stay in metres; do not scale them by 1.90/1.75. |
| Handheld crate, only when a still needs the two-handed `carry` clip | `res://assets/station_kit/cargo_crate.glb` at isotropic scale **0.418848** | **40.0 × 20.5 × 29.5 cm** | Two-handed at the chest. Not the 88 cm floor crate. Crate size is fixed; only the hold height changes with the character. |

Do not use ×0.199 on `cargo_crate.glb`. That shrinks the 95.5 cm source mesh to a 19 cm box.

Chin and crate top now come from a **measured chin on each rig**, not from a 1.90/1.75 scale. Crate height stays 20.5 cm. Crate top = measured chin − 0.06 m. Hold center = crate top − 0.1025 m.

| Character | Height | Measured chin | Hold center | Crate top |
|---|---:|---|---:|---:|
| Player, Coat A | 1.90 m | **1.565 m** (Loom, 2026-11-30). The old 1.68 m lands on the nose tip. | **1.40 m** | **1.505 m** |
| Other survivors | 1.75 m | **measure on rig** — the old 1.55 m was never measured on a survivor rig | measure on rig | measure on rig (chin − 0.06 m) |

On Coat A, a crate top of 1.505 m sits 6 cm below the measured chin, inside the 3–10 cm pass window. The old 1.30 m placement is a belly carry and fails.

---

## 2. Branches checked (fetched 30 Nov 2026)

| Branch | Tip | Used for |
|---|---|---|
| `alfred/t10-0107-fixes-2026-11-30` | `aac576ab20583c16106a55497b0b0cf39ce8d57a` | Latest gameplay + 0.10.7 fix spec. Worktree and all measurements. |
| `review/t10-playground-feedback-2026-11-30` | `7b6d3c82e341547224e135ea30f597dc1e9937bf` | Ancestor of the 0107-fixes branch (0.10.7 playground). |
| `alfred/t11-camp-construction-2026-11-29` | `e3184e5b3e5c8009bb826696e5e626d2a6a0df5b` | T11 shelter docs. No shipping doorway height yet. |
| `art/character1-slender-rig-trial-2026-11-30` | `16764771f0b7835b2885d9b5242d021046045ad1` | Coat A source height 1.901645 m. |
| `art/world1-upgrades-50-levels-2026-11-28` | `1e04d0dee0367c0dcfbb222047de7b7ef6b6b0ee` | World 1 upgrade art. No carry-crate scale. |
| `main` | `a4e643aeb563b6f9cfda8b840c0651d13326eec8` | Current 1.75 m `actor_height` contract. |

Godot units are metres (`HavenlineLevel1/assets/station_kit/catalog.json:1439`, `"units": "metres"`).

---

## 3. Repo facts

### 3.1 Heights in the repo today (before the 1.90 m player change)

- `HavenlineLevel1/layout.json:17-18` — a single `"actor_height": 1.75` and `"actor_radius": 0.31`. There is no separate player height.
- `HavenlineLevel1/opening.gd:124-125, :151-155, :158` — Character 1 loads `res://assets/characters/Character1.glb` into actor `ExactCharacter1`. The collision capsule and the visual both use `layout.actor_height`. `capsule.radius = layout.actor_radius` (0.31 m). `capsule.height = layout.actor_height` (1.75 m). The shape sits at `capsule.height * 0.5 + 0.035`, so the capsule top is about **1.785 m** today.
- `HavenlineLevel1/opening.gd:96-110` — `model()` sets `factor := height / bounds.size.y`, then `model_root.scale *= factor`, and grounds the AABB.
- `HavenlineLevel1/field_player_wardrobe.gd:61` — compact skins 2–4 are scaled to the same `actor_height`.
- `HavenlineLevel1/field_companion_motion.gd:24` — companions also use `layout.actor_height`.
- `HavenlineGodot/scripts/main.gd:360` and `HavenlineGodot/assets/harvesting_v1/t09_motion_fixture.gd:6, :100, :103` — the same 1.75 m contract: `MOTION_REVIEW_HEIGHT_METERS := 1.75`, comment "Match shipping Character 1's 1.75 m presentation scale."

**Measurement — shipping Character 1 mesh** (`HavenlineLevel1/assets/characters/Character1.glb`): world AABB height **0.979676 m** (width 0.99855 m, depth 0.40219 m). The factor that reaches 1.75 m is **1.786305**. Root node is `Armature`. Animation clips on this file: `preset:biped:idle`, `run`, `walk`, `chop`, `mine`, **`carry`**.

**Coat A source height, art branch only.** On `art/character1-slender-rig-trial-2026-11-30`:

- `tools/character1-slender-rig-trial-2026-11-30/source_identity/candidate_a/geometry-identity.json` — `world_dimensions_xyz` Y is **1.901645004749298** m (X 1.7248 m is the T-pose wingspan, Z 0.4905 m).
- `tools/character1-slender-rig-trial-2026-11-30/local_rig/render_native.py:13` — `height=1.901645`.
- `tools/character1-slender-rig-trial-2026-11-30/pipeline_tools/OFFLINE_RIG_WORKFLOW.md:58` — `--height 1.901645004749298`.

**Player and survivors do not share a model or scene path.** The player uses `res://assets/characters/Character1.glb` (`opening.gd:125`). The hired worker uses `res://assets/settlement_people/survivor_male_01.glb` through `field_human.gd:4, :37-42, :62` and `field_survivor.gd:105`, with **no** `actor_height` normalization. That worker mesh measures **1.50 m** tall in the file. A per-character height is therefore possible without splitting one GLB, but today the player's visual and capsule both read the single `layout.actor_height`.

### 3.2 What Character 1 actually carries in 0.10.7

The live visual is `field_carry.gd`, parented to the actor (not to a bone).

- `HavenlineLevel1/field_opening.gd:181` — `carry.setup(inventory, actor, FieldArt.make, ...)`.
- `HavenlineLevel1/field_carry.gd:10` — `FRAME_PATH := "res://assets/field_pack/carry_frame.glb"`.
- `HavenlineLevel1/field_carry.gd:100` — rack node name `FieldPack`.
- `HavenlineLevel1/field_carry.gd:107-108` — frame local `position = Vector3(0, 0.50, -0.36)`, `scale = Vector3(.76, .78, .78)`.
- `HavenlineLevel1/field_carry.gd:22, :33-36, :40-41` — `PACK_BASE := .91`; `PACK_TOP := 1.86`, with the comment "A full player rack ends at the keeper's crown. Further bundles keep their exact ledger quantities and use the last modeled packet in their own bay." `visual_top` defaults to `PACK_TOP`. `fit_to_viewport` defaults to `true` on the player.
- `HavenlineLevel1/field_character_motion.gd:2-3` — "Actor-local +Z is forward." The frame at z = −0.36 therefore sits on the **back**.

**How stacks are capped (player).** `_pack_position` itself does not clamp height (`field_carry.gd:195-203`). Visible layers are capped in `_layout_pack` (`:286-305`): `room` comes from `_headroom_bucket` (`:247-284`), which starts as `visual_top - PACK_BASE` (0.95 m when `visual_top` is 1.86) and, when `fit_to_viewport` is true, may shrink that room so the projected stack stays below a 20% screen top margin (`TOP_MARGIN := .20` at `:36, :272`) and below the HUD. `advance` (`:625-631`) re-runs that check as the camera moves. `qa_field_pack_bounds.gd:45-48, :137-138` requires the top of the visible mesh to stay at or below `PACK_TOP + 0.001`, and treats that cap as "the standing keeper's crown."

**Hired survivor pack, already a separate cap.** `field_survivor.gd:124-125` sets `pack.visual_top = 1.50*2.30/.80` (**4.3125 m**) and `pack.fit_to_viewport = false`. The comment at `:123` says the top of the carried food stands at roughly 2.3 worker heights. The 1.50 in that formula is the unscaled `survivor_male_01` mesh height, not 1.75. The worker pack is not bound by `PACK_TOP` 1.86.

**Measurement — `carry_frame.glb`.** Single node `ExpeditionPackFrame`. Raw AABB size **86.0 × 65.2 × 96.9 cm**. After the authored scale and position, in actor space:

| Axis | Min | Max | Size |
|---|---:|---:|---:|
| X | −0.327 | 0.327 | 0.654 m (65.4 cm) |
| Y | 0.594 | 1.102 | 0.508 m (50.8 cm) |
| Z | −0.571 | 0.185 | 0.756 m (75.6 cm) |

Stacked resources, not the frame mesh, go from `PACK_BASE` 0.91 m up to `PACK_TOP` 1.86 m on the player.

Against the two decided heights:

- **1.90 m player:** `PACK_TOP` 1.86 m sits **4 cm below** the crown. The pack is on the back, so it can sit above the measured 1.565 m chin without covering the face. That is closer to the "keeper's crown" comment than the current 1.75 m setup was.
- **1.75 m character using the player pack:** `PACK_TOP` sits **11 cm above** the crown. Viewport fitting can still lower the visible stack.
- The hired survivor already uses a different, much taller `visual_top`. `PACK_TOP` does not need to become a single shared number.

The pack is not bone-mounted. Palms and sheath sockets in `HavenlineLevel1/assets/characters/character1_sockets.json` are for the axe and pickaxe (`L_Hand`, `R_Hand`, `Spine02`). There is no crate, pack, or carry marker in that file.

### 3.3 The two-handed `carry` clip (no crate attached)

`HavenlineLevel1/character_kit.gd:60-61, :90-91, :96, :168-173` copies `preset:biped:carry` into `l1_actions/carry`, loops it, and holds the last frame when the lead is standing still and `carrying` is true. Tools, not a crate, are the only meshes this script parents to the palms. Because `resolve_tool` returns the tree tool during `carry` and `gripping` is true, `_place` can put the **axe between the palms** while the pack is still on the back.

**Measurement — clip comparison on `Character1.glb`.** The `preset:biped:carry` clip (1.1 s, effectively a held pose) brings the hands together in front of the torso. Relative to `preset:biped:idle` on the same FK path, hand spacing collapses and the midpoint moves forward and up. That is a **two-handed chest hold**, not a shoulder carry and not a free-armed backpack walk. When the character is moving and carrying, `character_kit.drive` uses locomotion instead, and the pack on the back is the visible cargo.

`field_human.gd:72-75, :218-231, :233-255` still has a procedural two-handed hold of a wood unit at `bundle.position = Vector3(0, .58, .235)` with palms at `Vector3(±.206, .650, .231)`. That path is for `survivor_male_01` and is hidden on the hired worker (`field_survivor.gd:233` and later `actor.bundle.hide()`). It is not Coat A.

### 3.4 Crate assets in the repo are floor stock, not a carried prop

`res://assets/station_kit/cargo_crate.glb`, node `cargo_crate`.

- `HavenlineLevel1/assets/station_kit/cargo_crate.glb.import:21-22` — `nodes/apply_root_scale=true`, `nodes/root_scale=1.0`.
- `HavenlineLevel1/field_station_kit.gd:35-38` — installed width **0.88 m**, socket `StackTop` at (0, 0.45, 0).
- `HavenlineLevel1/field_station_kit.gd:93-95` — isotropic scale `definition.width / authored.size.x`, then grounded.
- `HavenlineLevel1/assets/station_kit/catalog.json:747-779` — catalog units metres; `next_use` is "reusable physical stock module"; installed `geometry_bounds` **88.0 × 45.0 × 64.9 cm**; `StackTop` at y = 0.45 m.

**Measurement — raw `cargo_crate.glb` AABB:** **95.50 × 48.80 × 70.40 cm** (X × Y × Z). Station-kit scale to width 0.88 m: **0.921466**. Installed size matches the catalog.

The same GLB is reused as `fuel_donor` in `HavenlineLevel1/field_art.gd:5, :20, :66` at width **1.34 m** (scale 1.403 relative to the raw mesh). That is the fuel-salvage donor crate on the ground, not a carry prop. `fish_crate` / `fish_crate_empty` (`field_station_kit.gd:20-28`) are shore stock.

### 3.5 Where ×0.199 comes from

- `HavenlineLevel1/wood_stock_view.gd:3-5, :46-51` — instances `res://assets/studio/wood_bundle_v3.glb`, caps it at `CAP := Vector3(.40, .22, .24)`, isotropic `factor := min(CAP / original.size)`, and parks it behind the actor with 25 mm clearance. It is not bone-mounted.
- `HavenlineLevel1/field_opening.gd:170` — `wood_stock_view.hide()` in the field / playground scene.
- `HavenlineLevel1/tests/test_wood_stock_view.gd:53` — asserts a 1.75 m hero and fitted bounds no larger than 0.4001 × 0.2201 × 0.2401 m.

**Measurement — `wood_bundle_v3.glb`:** raw size **1.90379 × 1.25618 × 1.51242 m**. The tight cap axis is Z: `0.24 / 1.51242 = 0.15868657`. Fitted size **0.30211 × 0.19934 × 0.24000 m** (30.2 × 19.9 × 24.0 cm). Also written in `Docs/RepositoryArchive/HavenlineWIP/2026-11-25/transfer/art-readiness/README.md:9`.

**0.19934 m is a fitted dimension, not a scale.** The actual bundle scale is **×0.1587**. No `0.199` scale constant appears in `.gd`, `.tscn`, or `.import` files on the six branches.

### 3.6 Camera follow (player)

This is an orthogonal follow camera, not a first-person eye.

- `HavenlineLevel1/opening.gd:27-28, :166-170` — `AUTHORED_CAMERA_OFFSET := Vector3(7, 11, 11)`, `camera_follow_offset` starts there, projection orthogonal, `camera.size = 13.0`. The camera sits at `actor.position + camera_follow_offset`.
- `HavenlineLevel1/field_opening.gd:89-91` — the field scene uses `field_camera.update`.
- `HavenlineLevel1/field_camera.gd:182-193` — the lead framing rectangle uses `head := float(world.layout.actor_height)*basis.y.y`, then `Rect2(Vector2(-.51, -head-.105), Vector2(1.02, head+.205))`. The follow base is `feet + world.camera_follow_offset`. There is no separate eye-height or look-at bone. If the player becomes 1.90 m and `actor_height` stays 1.75, this head rectangle will be short.
- `HavenlineLevel1/field_defense_tower.gd:68` — tower sightline height also uses `layout.actor_height`.

### 3.7 Door, garage, storehouse, and shelter clearances

**Storehouse (shipping, clearance problem for a 1.90 m player).**

- `HavenlineLevel1/field_storage_house.gd:6-7` — `res://assets/storage_house/camp_storehouse.glb` and `connected_storehouse.glb`.
- **Measurement — `camp_storehouse.glb`:** door leaves `DoorLeft` / `DoorRight` run from y = 0.198 to **1.832 m**. Facade and back wall reach **1.860 m**. The roof mesh starts at **1.825 m**. Collision boxes in `field_storage_house.gd:71-75, :91-97` are only **1.70 m** tall (front/back walls: center 0.85, size.y 1.70). A 1.90 m player, and a capsule whose top would sit near 1.935 m, would clip the door header, the roof soffit, and pass over the current collision.

**Garage (shipping, enough headroom).**

- `HavenlineLevel1/assets/snow_truck/snow_garage.glb.import:21-22` — `root_scale=1.0`.
- **Measurement — `snow_garage.glb`:** overall height **3.998 m** (top y = 3.960). `MeshyGarageRoofAndGables` starts at **2.405 m**. The open bay is clear above 2.0 m. A 1.90 m player fits.

**T11 shelter (not shipping).** On `alfred/t11-camp-construction-2026-11-29`, `Docs/Design/CampShelter/2026-11-29/Starter-game-candidate.md` records a provisional **2.8 m** shelter height and says no shipping scale has been selected. `reinforced-review/doorway_clearance.py` is a mesh-intersection check in a local box, not a locked gameplay lintel. Per Alfred, 2026-11-30, every T11 walk-through opening must still provide at least **2.0 m** of door, lintel and soffit clearance when it ships.

The 0.9 m garage/belt figure in the 0.10.7 fix spec is horizontal plot clearance, not headroom.

---

## 4. Design decisions

### D1. Two heights, crate unchanged

- Player (Coat A): **1.90 m**. Use the source at **1.901645 m**. Do **not** apply ×0.920257.
- Other survivors, including companions 2–4: **1.75 m** (`layout.json` `actor_height`). Only the player is 1.90 m.
- Every walk-through opening (storehouse doors, soffit and collision, T11 shelters, and any later doorway) is at least **2.0 m** clear.
- Handheld crate stays **40.0 × 20.5 × 29.5 cm** (`cargo_crate.glb` × **0.418848**).
- Crate top comes from the measured chin of each rig: top = chin − 0.06 m, and must stay between chin − 0.10 m and chin − 0.03 m. On Coat A the measured chin is **1.565 m**, so the crate top is **1.505 m** and the hold center is **1.40 m**. Do not use the old scaled figures (chin 1.68 m / top 1.30 m on Coat A, or chin 1.55 m / top 1.20 m on a 1.75 m survivor).
- Crate size does not change with character height. For 1.75 m survivors, measure the chin on that rig before setting a crate top; no number is given here.

### D2. Canonical traveling carry is the FieldPack, on the back

For Coat A walk / run / field-loop shots, use `res://assets/field_pack/carry_frame.glb` (node `ExpeditionPackFrame`) as a child of the actor, equivalent to `FieldPack`:

- Local position `(0.00, 0.50, −0.36)` m
- Local scale `(0.76, 0.78, 0.78)`
- Actor +Z is forward, so the frame sits on the back
- These values stay in metres. Do not multiply them by 1.90/1.75.
- Resource stacks, if shown on the player, stay in the authored bays and do not rise above `PACK_TOP` 1.86 m, which now sits 4 cm below the 1.90 m crown.

Do not replace this pack with a crate in those shots.

### D3. Handheld crate, only for two-handed `carry` stills

When a render holds the `preset:biped:carry` / `l1_actions/carry` pose and needs an object in the hands, use `res://assets/station_kit/cargo_crate.glb` (node `cargo_crate`) at scale **0.418848**, size **40.0 × 20.5 × 29.5 cm**.

- Pose: **two-handed at the chest**. Not a shoulder carry, and not a belly carry.
- Hands: `L_Hand` and `R_Hand` with palms on the left and right end walls at about the crate's mid-height (about 10 cm up from the crate floor). Elbows bent, forearms roughly level.
- Crate center between the palms. The crate face stays at least **5 cm** in front of the chest, with no intersection with the coat or hands.
- On Coat A, crate top **1.505 m**, hold center **1.40 m**. On a 1.75 m survivor, set those heights from that rig's measured chin (top = chin − 0.06 m) once it has been measured.
- The crate top must stay between chin − 0.10 m and chin − 0.03 m, and no part of the crate may cover the mouth or nose in the front or in-game camera views.
- Do not also show the 88 cm floor crate, or the axe, in the arms.

### D4. What not to use

- ×0.199, or ×0.1587, on `cargo_crate.glb`
- ×0.920257 on Coat A (that shrink-to-1.75 plan is dropped)
- Floor `cargo_crate` at 0.9215 / 88 cm, or `fuel_donor` at 1.34 m, in the hands
- `fish_crate` as the Coat A carry prop
- `wood_bundle_v3.glb` as a stand-in crate
- The hired-survivor chest bundle, or that mesh's 1.50 m unscaled height, as the Coat A reference

---

## 5. Acceptance tests (pass / fail, measurable in the editor)

### Coat A / player shots (1.90 m)

1. **Pass** if the Coat A / Character 1 visual AABB in actor space has `size.y` within 1 cm of **1.90 m** (or the source 1.901645 m). **Fail** if the body is scaled by 0.920257 to 1.75 m.
2. **Pass** if a handheld crate is `cargo_crate.glb` at uniform scale **0.418848** (world size 0.400 × 0.205 × 0.295 m, ±1 cm), its top is at about **1.505 m** (hold center about **1.40 m**), that top is between **1.465 m** and **1.535 m** (chin 1.565 m − 0.10 m to − 0.03 m), no part of the crate covers the mouth or nose in the front or in-game camera views, the crate face is at least 5 cm in front of the chest, and nothing intersects the coat or hands. **Fail** if the scale is 0.199, 1.0, 0.9215, or 1.403, if the top is at the old **1.30 m** placement (a belly carry), or if the crate covers the mouth or nose.
3. **Pass** if `ExpeditionPackFrame` has local position `(0, 0.50, −0.36)` and scale `(0.76, 0.78, 0.78)`, mostly at negative Z, and any shown player stacks end at or below `PACK_TOP` 1.86 m.

### Other-survivor shots (1.75 m)

4. **Pass** if a 1.75 m survivor visual AABB has `size.y` within 1 cm of 1.75 m (once that character is normalized; today's hired `survivor_male_01` mesh is still 1.50 m unscaled — see §7).
5. **Pass** if the same 40.0 × 20.5 × 29.5 cm crate, when used in a two-handed still on a 1.75 m survivor, has its top at that rig's measured chin − 0.06 m, inside the chin − 0.10 m to chin − 0.03 m window, once that chin has been measured on the rig. Do not use the old 1.20 m top or 1.55 m chin. **Fail** if those old numbers are used, or if the crate covers the mouth or nose.
6. **Pass** if, in an orthogonal or playground-style oblique view, and in the in-game camera view, the head, both eyes, mouth, and nose remain visible above the crate, and the crate does not intersect the coat or hands.

---

## 6. Open questions

1. Coat A source bytes were recorded as absent on an earlier art-branch commit (`tools/character1-slender-rig-trial-2026-11-30/coat-a-source-blocker-manifest.json`). This spec uses the measured candidate-A height of 1.901645 m. If a later Coat A GLB arrives already at some other height, keep the player at 1.90 m and do not quietly shrink to 1.75 m.
2. T11 camp-construction docs do not add a carry-crate scale. Floor `cargo_crate` at 88 cm remains the stock-module size if a storage-house still needs a crate on the ground.
3. The hired worker's 4.3125 m pack cap is tied to a 1.50 m mesh and a "2.3 worker heights" look. If that worker is later presented at 1.75 m, Forge should revisit that formula rather than inherit `PACK_TOP` 1.86.
4. The 1.75 m survivor chin is still **measure on rig**. `survivor_male_01.glb` has no reliable chin landmark (face and hood share one primitive; Head bone only). Companions 2–4 use different GLBs. Once Loom or Forge measures a chin on the intended 1.75 m rig, set crate top = chin − 0.06 m. Do not scale Coat A's 1.565 m chin, or any 1.50 m mesh height, by 1.75/1.90 or 1.75/1.50.

---

## 7. Forge after 0.10.8

Do not fold these into the 0.10.8 playground fixes. Each item needs a repo citation and a pass/fail test. Player and hired survivor already use **different** scene paths (`Character1.glb` vs `survivor_male_01.glb`), so a per-character height does not require splitting one model. Companions 2–4 currently read the same `actor_height` as the player (`field_player_wardrobe.gd:61`, `field_companion_motion.gd:24`); after the player height splits off, they must remain on the 1.75 m survivor height.

### (1) Separate player height, capsule height, and radius

**Today:** one `actor_height` 1.75 m and `actor_radius` 0.31 m in `layout.json:17-18`. The player's capsule and visual both use it (`opening.gd:151-155, :158`). Compact skins 2–4 and companion motion also use that same `actor_height` (`field_player_wardrobe.gd:61`, `field_companion_motion.gd:24`).

**Needed:** a distinct player height of 1.90 m (Coat A source 1.901645 m, unnormalized). Keep **1.75 m** for hired survivors and for **companions 2–4**. Only Coat A, the player, is 1.90 m. Recommended player capsule: `height` 1.90 m, `radius` 0.31 m unless art review says otherwise, with the same `shape.position.y = height * 0.5 + 0.035` pattern (capsule top near **1.935 m**).

**Pass** if the player's collision capsule height is 1.90 m ±1 cm and the Coat A visual AABB height is 1.90 m ±1 cm, while hired survivors and companions 2, 3 and 4 stay at 1.75 m ±1 cm (visual and capsule where they have one). **Fail** if a single height still drives the player and the companions, if companions 2–4 become 1.90 m, or if the player remains 1.75 m.

### (2) Camera follow offset and eye / look-at height

**Today:** orthogonal camera, offset `Vector3(7, 11, 11)` from the feet (`opening.gd:27-28, :166-170`). Framing uses `layout.actor_height` as the head height (`field_camera.gd:182-193`). There is no first-person eye bone. Tower sightlines also use `actor_height` (`field_defense_tower.gd:68`).

**Needed:** the lead rectangle, and any sightline that is meant to reach the player's crown, should use the **1.90 m** player height, not 1.75, once the player is taller. The authored (7, 11, 11) offset can stay unless composition tests fail.

**Pass** if, with the player at 1.90 m, `qa_field_camera_composition` (or the same composition checks) still keeps the player's head inside the lead rectangle at the 13 m orthogonal size, and the follow base remains `feet + camera_follow_offset`. **Fail** if the camera still frames a 1.75 m head on a 1.90 m body, or if the head is clipped by the HUD.

### (3) Door, shelter, garage, and storehouse clearances

**Today, measured:**

- Storehouse doors end at **1.832 m**, roof soffit starts at **1.825 m**, collision walls are only **1.70 m** tall (`camp_storehouse.glb`; `field_storage_house.gd:71-75`). A 1.90 m player **will clip**.
- Garage roof/gables start at **2.405 m** (`snow_garage.glb`). A 1.90 m player **fits**.
- T11 shelter: provisional 2.8 m overall height, no shipping scale or locked lintel yet.

**Needed:** every walk-through opening has at least **2.0 m** of door, lintel and soffit clearance, including the storehouse doors, the storehouse roof soffit and its collision, and T11 shelters. Raise or recut those storehouse parts so a 1.90 m player capsule (top about 1.935 m) passes through with at least 2.0 m clear and no collision contact. Apply the same 2.0 m floor to any T11 shelter doorway when it ships. The garage already clears 2.0 m (roof/gables start at 2.405 m) and needs no height change for this decision.

**Pass** if a 1.90 m player capsule (top about 1.935 m) passes through every door — storehouse doors, under the storehouse soffit, the garage bay, and T11 shelter doorways — with at least **2.0 m** clear and no collision contact. **Fail** if the 1.832 m doors, 1.825 m soffit, or 1.70 m wall boxes are left unchanged, or if any walk-through lintel or soffit is under 2.0 m.

### (4) PACK_TOP for both heights

**Today:** player `PACK_TOP` is **1.86 m**, capped in `_layout_pack` / `_headroom_bucket` (`field_carry.gd:33-41, :247-284, :286-305`), with a viewport shrink when `fit_to_viewport` is true. The hired survivor already has a separate `visual_top` of **4.3125 m** (`field_survivor.gd:124-125`).

**Finding:** 1.86 m is **4 cm below** a 1.90 m player's crown and **11 cm above** a 1.75 m crown. It does **not** need to become a single shared value. **Decision:** keep `PACK_TOP` 1.86 m for the player — it now sits just under the new crown. The pack is on the back, so sitting above the measured 1.565 m chin is expected and is not a face-cover problem. Do not raise it to 1.90 or 2.02 (1.86 × 1.90/1.75) without a fresh HUD/camera headroom test. Keep the worker pack on its own cap. Viewport fitting remains the camera-safety valve for the player (`TOP_MARGIN` 0.20).

**Pass** if a full player rack's visible mesh top is ≤ 1.86 m and below the 1.90 m crown, a 1.75 m survivor does not inherit a pack top that sticks 11 cm above that survivor's head unless a separate worker cap is still expressly authored, and `qa_field_pack_bounds` still holds for the player. **Fail** if one `PACK_TOP` is applied to both bodies and either clips the 1.90 m head-adjacent HUD or leaves an 11 cm tower on a 1.75 m survivor's player-style pack.

### (5) Axe in the hands during a carry

**Today:** `character_kit.gd:60-61, :90-96` treats standing `carry` as a gripping action and can place the axe between the palms, while `FieldPack` is still on the back. This is on the player kit, not the hired-survivor `field_human` path.

**Needed:** during carry, do not put the axe (or pick) in the hands. Sheath it, as walk-and-carry already does.

**Pass** if, when the player is standing still with a carried load, `l1_actions/carry` can play and neither the axe nor the pick is visible in the palms (they stay on the `Spine02` sheath). **Fail** if the axe is parented between `L_Hand` and `R_Hand` during carry.

---

## 8. Short list for Loom

1. Stop using ×0.199. That number is the 19.9 cm height of the fitted wood bundle, not a crate scale.
2. Render Coat A at **1.90 m** (source 1.901645 m). Do not shrink it by ×0.920257.
3. Other survivors, including companions 2–4, stay at **1.75 m**. Only Coat A is 1.90 m.
4. Traveling carry: back pack `carry_frame.glb` at position `(0, 0.50, −0.36)` and scale `(0.76, 0.78, 0.78)`, in metres, unscaled.
5. Two-handed carry stills only: `cargo_crate.glb` at scale **0.418848**, size **40.0 × 20.5 × 29.5 cm**, held at the chest with palms on the end walls at mid-height, elbows bent, forearms roughly level, and the crate face at least 5 cm in front of the chest. On Coat A, crate top **1.505 m** (measured chin **1.565 m**, hold center **1.40 m**). The old 1.30 m top is a belly carry and fails. On a 1.75 m survivor, measure the chin on that rig, then set crate top = chin − 0.06 m; do not use 1.20 m / 1.55 m.
6. The 88 cm `cargo_crate` stays a floor stock module.

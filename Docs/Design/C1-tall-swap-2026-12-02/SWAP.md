# C1 Coat A 1.90 m swap package (Loom, 2026-12-02)

For Forge and Anvil. Branch `alfred/c1-tall-swap-2026-12-02`, one fast-forward commit on top of Forge's prep `b0eb8137` (base `dd4b1a17`). Hashes are in `MANIFEST.json`.

## 1. What is committed
| Repo path | What |
|---|---|
| `HavenlineLevel1/assets/characters/Character1CoatA190.glb` | The game-ready hero: 1 mesh, 1 primitive, `Material_0` with the albedo embedded, 1 skeleton, 64 bones, clips `Idle`/`Walk`/`Run`/`FieldRun`. No tools or props. Kaleb approved committing this file. |
| `HavenlineLevel1/assets/characters/Character1CoatA190.glb.import` | Same params as `Character1Fresh.glb.import` (extract embedded images, `gltf/embedded_image_handling=1`). |
| `Docs/Design/C1-tall-swap-2026-12-02/*` | This file, `MANIFEST.json`, `clip_map.json`, `socket_offsets_c1coatA190.json`, `clips_build_log.json`, `tools/`. |

`Character1Fresh.glb` is untouched, so its pinned sha still holds. No code is changed in this commit.

## 2. Rig: why it works with the procedural poser
- The game does use a GLB AnimationPlayer for locomotion. `orbit_locomotion.gd` `bind()` needs exactly one AnimationPlayer with clips named `idle`, `walk` and `run` (compared lowercased). `use_field_run()` also needs `fieldrun`, and both the field player and the companion call it. All four are in the GLB.
- Everything else is procedural (`field_character_motion.gd`, `gait_motor.gd`, `forester_gait.gd`, `field_player_wardrobe.gd`): the actions, outsole planting, crouch support, leg IK, arm IK and glove clearance.
- Skeleton:
  - The skeleton uses exactly Character1Fresh's 64 bone names and hierarchy (Root, Pelvis, Spine, Chest, Neck, Head, Clavicle/UpperArm/Forearm/Hand, fingers, Thigh/Shin/Foot/Toe and the Boot* helpers).
  - Every bone's rest rotation equals Fresh's (max deviation 2.6e-6). `forester_gait._seat_leg` (`Basis(Vector3.RIGHT, pitch)` on Foot) and the tool staging curves depend on those rest axes.
  - Joint positions are the Coat A joints.
  - The Boot* helper bones have zero weight. They're positioned like Fresh's relative to their anchors.
- Skin:
  - The Mixamo groups are renamed or merged: Spine1→Spine, Thumb3/4→Thumb2, finger 4→3, HeadTop/headfront→Head, Toe_End→Toe.
  - Shin and Thigh weight on vertices below 6 cm was moved to Foot. The game samples outsole contacts from vertices below 2.7 cm and needs them on Foot/Toe only. Without this fix, all 9 action checks failed on 13–43 mm of boot drift.
- Clips (`clip_map.json`):
  - The clips are the v11 leg-checkpoint idle/walk/run, retargeted by world-space rotation offset.
  - Each clip is retimed so the game's stride constants equal the clips' true stride: Walk ×1.234 (1.3822→1.12 m/s), Run ×1.707 (4.8478→2.84), FieldRun ×1.360 (4.8478→3.5651). No locomotion constants need to change.
  - In Walk the whole body sits 11.4 mm lower, with the left boot IK-held. In the source clip the right outsole never reached the floor.
- **Knee and leg verdict:** the legs look right under the poser. `qa_t06_character_motion.gd` passes **45/45** on the tall GLB at b0eb8137, the same as Fresh's 45/45 baseline, with walk and run grade tests, launch continuity and all 9 actions. No code changes are needed for the legs.
- Known look differences:
  - Run heel-kick height is up to 0.75 m (Fresh 0.14 m). This is the authored natural run.
  - In the field, the player and companion only ever use FieldRun (`run_only`), so the knee-bend Walk clip shows only where `run_only` is false.

## 3. Exact changes Forge makes (at b0eb8137 line numbers)
1. `HavenlineLevel1/opening.gd:124`: `load("res://assets/characters/Character1.glb")` → `load("res://assets/characters/Character1CoatA190.glb")`
2. `HavenlineLevel1/orbit_opening.gd:13`: `preload("res://assets/characters/Character1Fresh.glb")` → `preload("res://assets/characters/Character1CoatA190.glb")`. This is the main scene: `field_opening.gd` extends `orbit_opening.gd`.
3. `HavenlineLevel1/field_companion_motion.gd:4`: the same repoint.
4. Pinned sha: `field_character_motion.gd:4` `MODEL_SHA256` is checked at `tests/qa_t06_character_motion.gd:167` against **Character1Fresh.glb**. If you repoint the pin, the new sha256 is in `MANIFEST.json` → `committed_binary`. `tests/qa_t06_companion.gd:7` also names Character1Fresh.glb; repoint it if the companion test should cover the new body.
5. `layout.json` `actor_height` 1.90: already done in b0eb8137. The game scales the GLB's bind AABB (1.9016 m) to 1.90, so the factor is 0.99916. The smoke test measured the hero box at 1.900 m with the feet at y=0.

## 4. Albedo compression (Forge to set; not done in the commit)
- On import, Godot extracts `Character1CoatA190_Image_0.jpg` (albedo, 2048²), `_Image_1.jpg` (metal-rough) and `_Image_2.png` (normal) next to the GLB, with default `.import` files: `compress/mode=0` (lossless), `detect_3d/compress_to=1`. Fresh's extracted PNGs behave the same way today and are not committed.
- A pre-written `Character1CoatA190_Image_0.jpg.import` without the `.jpg` itself BREAKS the import. I tested this: Godot then skips extracting Image_0 and fails to load it. So don't commit a lone image `.import`.
- To ship the albedo as VRAM-compressed high quality (ASTC 4×4 on Android, the shipping path Warden scored), commit BOTH of these. That is a loose image, so it needs Kaleb's OK:
  - `Character1CoatA190_Image_0.jpg`, as extracted
  - its `.import` with `compress/mode=2`, `compress/high_quality=true`. A ready copy is in the private `repo-layout/`.
- Without that, the albedo ships exactly as Fresh's does today.

## 5. Tools
- The tools are not baked in.
- The hand-bone world scale in game is **0.9992**, against Fresh's 1.0000 (smoke test). So `forester_tool_staging.gd` 0.45 (axe) and 0.50 (pick) need **no retune for bone scale**.
- `forester_tool_staging.gd` positions are in Fresh's Hand-bone frame. The rest rotations match Fresh, but the Coat A hand is longer. Watch the carry grips in the first in-game capture.
- Orbit: b0eb8137 sets TOOL_SCALE 0.50 for axe-meshy and pickaxe-meshy (about 0.95 m each). Compass's art lengths are axe 0.446644 (0.85 m) and pickaxe 0.515017 (0.98 m). The v11 grip sockets were seated at Compass's scales.
- `socket_offsets_c1coatA190.json` holds the v11 sockets re-expressed in the new `Hand.L`/`Hand.R` axes (rel_new = HandNew⁻¹ · HandOld · rel_old; the v7 and v11 hand rests are identical). They're for a BoneAttachment3D on `Hand.L`/`Hand.R`, and their scale stays 0.446644/0.515017. At 0.50 the hands would sit at different points along the haft. Compass/Kaleb pick one scale, and I re-seat if it isn't Compass's.

## 6. Coat mask (Anvil)
- The tall hero needs its own mask. Anvil's `placeholder_coat_mask.png` fits the SHORT Character1Fresh UVs only.
- New mask: private `game/Character1CoatA190_coat_mask.png`, 2048² L, values 0 and 255. It's in the same UV layout as the tall GLB's `Image_0`. White is the blue coat shell, including the skirt below the belt, plus orange coat accents. Black is everything else.
- It's made with `tools/seg190.py`, which is Anvil's `seg.py` re-thresholded for the 1.90 m proportions. Preview: evidence `coat_mask_preview_views.png`.
- Known limits: a few tiny orange hem accents stay unmasked, and small stains on the coat stay black.
- For PR #123 the mask must go in the repo, at a path such as `HavenlineLevel1/data/store/c1_coatA190_coat_mask.png`, staged in private `repo-layout/`. That needs Kaleb's OK, because it's a loose PNG. Point the shader's mask uniform at it when the hero is Character1CoatA190.

## 7. Crowd LOD
- Private `game/Character1CoatA190_crowd.glb`: the same 64-bone rig, clips and sole fix, built from the Warden-passed v11 crowd mesh (ce04be72) with its 2048 crowd albedo.
- Nothing in `HavenlineLevel1` loads a C1 crowd LOD today. The swap does NOT need it in the repo; it's needed only if a crowd or roster path for C1 is added later.

## 8. Smoke test (run at b0eb8137 with items 1–3 applied as temporary local edits, after a clean `--import`)
- `godot --headless --fixed-fps 60 --path HavenlineLevel1 --script res://tests/qa_t06_character_motion.gd`: exit 0, **45/45 checks pass**.
  - walk_level outsole min 1.3/1.5 mm, 168 supported samples
  - run_grade 0.2/0.2 mm
  - launch max ground-point step 8.8 mm/tick
  - action boot drift 0.0 mm
  - pose CPU p95 72 µs
- `xvfb-run -a godot --rendering-driver opengl3 --path HavenlineLevel1 --script res://tests/smoke_c1_tall_swap.gd -- <outdir>` (copy `tools/smoke_c1_tall_swap.gd` into `tests/` first): exit 0, no errors. It runs the live `field_opening.tscn` with real touch input through idle, drag, run and idle, and captures 4 game-camera frames.
  - Report: 64 bones, hero box height 1.900 m, feet at y=0, hand scale 0.9992.
  - A drag in the field is always FieldRun at 6.25 m/s.
- Clearance: the old storehouse lintel is at 1.688 m. The rev5 storehouse with its 2.12 m door fixes it (Forge's note).

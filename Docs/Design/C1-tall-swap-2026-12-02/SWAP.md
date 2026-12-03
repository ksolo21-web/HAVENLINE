# C1 Coat A 1.90 m swap package (Loom, 2026-12-02)

For Forge and Anvil. Branch `alfred/c1-tall-swap-2026-12-02`: `c660623a` (GLB package, on Forge's prep `b0eb8137`) → Forge `3608b3e3` (load paths + pins repointed) → **update 2** (this commit: mask, compressed albedo, 0.50 grips, companion reach fixes; see section 9). Hashes are in `MANIFEST.json`.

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
1. ~~`HavenlineLevel1/opening.gd:124`~~ **Correction (update 2): do NOT repoint this line; revert it to `Character1.glb`.** It is the legacy `opening.tscn` path. Its `character_kit.gd` needs the old `Character1.glb` rig (`L_Hand`/`R_Hand`/`Spine02` in `character1_sockets.json`) and its `preset:biped:chop/mine/carry` clips. Neither Fresh nor Coat A has those (Fresh clips: `Idle`/`Run`/`Walk`/`FieldRun`). The live game (`field_opening.tscn` → `orbit_opening.gd`) overrides `opening_character_scene()` and replaces `character_kit` with `weapon_orbit.gd`. See section 9.
2. `HavenlineLevel1/orbit_opening.gd:13`: `preload("res://assets/characters/Character1Fresh.glb")` → `preload("res://assets/characters/Character1CoatA190.glb")`. This is the main scene: `field_opening.gd` extends `orbit_opening.gd`.
3. `HavenlineLevel1/field_companion_motion.gd:4`: the same repoint.
4. Pinned sha: `field_character_motion.gd:4` `MODEL_SHA256` is checked at `tests/qa_t06_character_motion.gd:167` against **Character1Fresh.glb**. If you repoint the pin, the new sha256 is in `MANIFEST.json` → `committed_binary`. `tests/qa_t06_companion.gd:7` also names Character1Fresh.glb; repoint it if the companion test should cover the new body.
5. `layout.json` `actor_height` 1.90: already done in b0eb8137. The game scales the GLB's bind AABB (1.9016 m) to 1.90, so the factor is 0.99916. The smoke test measured the hero box at 1.900 m with the feet at y=0.

## 4. Albedo compression (committed in update 2, Kaleb OK 11:46 AM)
- Committed: `HavenlineLevel1/assets/characters/Character1CoatA190_Image_0.jpg` (the albedo exactly as Godot extracts it from the GLB, 2048², sha `a684df01…`), plus its `.import` with `compress/mode=2` and `compress/high_quality=true`.
- `_Image_1.jpg` (metal-rough) and `_Image_2.png` (normal) are still extracted on import and not committed, the same as Fresh's.
- Verified with a fresh-clone-style import (`.godot` deleted, Image_1/2 deleted, jpg plus .import present):
  - exit 0, no import errors
  - the jpg bytes are unchanged after re-extraction
  - the generated `.import` keeps mode=2/hq, with `"vram_texture": true` and `imported_formats ["s3tc_bptc","etc2_astc"]`
  - the GLB's `Material_0.albedo_texture` resolves to `res://assets/characters/Character1CoatA190_Image_0.jpg` (CompressedTexture2D, BPTC on desktop)
  - Note: with `high_quality=true`, Android gets ASTC 4×4 and desktop gets BPTC. ETC2 is not produced for this texture.
- A lone `.import` without the jpg still breaks the import, so always keep the two together.

## 5. Tools: grips re-seated at Forge's uniform 0.50 (update 2)
- Kaleb chose Forge's size: axe-meshy and pickaxe-meshy both at uniform 0.50 (axe 0.952 m, pick 0.951 m). Orbit `TOOL_SCALE := 0.50` (`weapon_orbit.gd:24`) is unchanged, and no orbit numbers change.
- `socket_offsets_c1coatA190.json` (rewritten) holds the four grips at scale 0.50 in `Hand.L`/`Hand.R` axes. They're for a future BoneAttachment3D on those bones. The hand-bone world scale in game is 0.9992. Each hand keeps its approved palm-centre distance from the butt, in metres: axe L 12.5 cm, axe R 29.4 cm, pick L 23.9 cm, pick R 52.4 cm.
  - axe L, pick L, pick R: re-seated with the v6 `grip_test2.py` at `--scale 0.5` on the v11 hero hand (first-contact palm seat, digits closed to contact). All three: 0 mm penetration, 0 verts >1 mm, palm gap 0.5–1.0 mm, no hand self-intersections. Digit gaps: pick L pinky 8.8 mm, pick R thumb 10.9 mm (v6 pick R also had an open thumb). All others are ≤1.3 mm.
  - axe R: the `grip_test2` run hung twice, so I stopped per the two-failure rule. It's an analytic rescale of the approved v11 seat: same hand-space handle point, same palm-centre distance, and the axis moved off the palm by the handle-radius change. Contact isn't re-measured; expect about 1–2 mm.
  - Method and inputs: `tools/reseat_sockets_050.py`.
- The CARRIED tools in game do not use these sockets yet. See section 9 for what positions them and the fix.

## 6. Coat mask (committed in update 2, Kaleb OK 11:46 AM)
- `HavenlineLevel1/data/store/c1_coatA190_coat_mask.png` (sha `cbccba5d…`), plus the Godot-generated `.import` (lossless, mode=0). It's 2048², L mode, values 0/255, in the same UV layout as `Character1CoatA190_Image_0.jpg`. White is the blue coat shell, including the skirt below the belt, plus orange coat accents.
- It's made with `tools/seg190.py`. Preview is in the c660623a evidence (`coat_mask_preview_views.png`).
- Known limits: a few tiny orange hem accents stay unmasked, and small stains on the coat stay black.
- Anvil: point the store shader's mask uniform at it when the hero is Character1CoatA190. `placeholder_coat_mask.png` fits the short Fresh UVs only.

## 7. Crowd LOD
- Private `game/Character1CoatA190_crowd.glb`: the same 64-bone rig, clips and sole fix, built from the Warden-passed v11 crowd mesh (ce04be72) with its 2048 crowd albedo.
- Nothing in `HavenlineLevel1` loads a C1 crowd LOD today. Kaleb (11:46 AM): keep it private. It is not committed.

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

## 9. Update 2: companion grips and pivot, kit path, results (on Forge 3608b3e3)
### Why `qa_t06_companion` was 13/15
- **Grips (0.318 m axe, 0.225 m pick):** this is proportion, not hand-bone axes or scale. Fresh is a stylized figure: at 1.90 its shoulders are at 1.077 m, pelvis 0.706 m, arm 0.50 m. Coat A is realistic: shoulders 1.438 m, pelvis 1.002 m, upper arm + forearm 0.44 m.
  - The companion's tool path (`field_companion_motion.clear_tool_path`, which keeps the edge on the forester's strike point) puts the grips at 0.47–0.75 m above the floor. That is 0.63–0.78 m from the tall shoulders, out of arm reach.
  - `grip_tool` closes the gap with a crouch/lean "brace", capped by `brace_limit` (.21 axe / .32 pick, tuned for Fresh).
  - Raising the arms or the GLB can't fix this without re-proportioning the art, and grip-point moves along the haft gain only about 7 cm.
- **Pivot gap (0.137 m):** the pivot captures both boots on its first frame. With the tall FieldRun's high heel recovery, the captured support boot can be 0.63–0.76 m up and 0.5 m behind. `gait_motor.follow_pivot` may lower the pelvis by at most 0.12 m to plant it, which is enough for Fresh's 0.14 m kick but not for this one.
### Code constants changed on this branch (Forge, please review)
1. `HavenlineLevel1/field_companion_motion.gd:120`, brace limit `.32 if mining else .21` → `.65`:
   `motion.grip_tool(actor.mining_tool if mining else actor.tool, PICK_GRIPS if mining else AXE_GRIPS, .65, mining, phase)`
2. `HavenlineLevel1/gait_motor.gd:328`, pivot pelvis drop cap `.12` → `.30`:
   `support_action(hip.direction_to(floor_boot.origin) * minf(.30, beyond + .002))`
   `follow_pivot` is called only from `field_companion_motion.gd:103`.
- Tried and not kept: a deeper spine lean in `field_character_motion.gd:294` (`-0.35` → `-0.6`/`-0.8`) did not help. Brace `.45` gave 0.084/0.099 m and `.50` gave 0.036/0.058 m. Below `.55` fails.
- **Visual cost:** while working, the companion crouches deeply. The pelvis drops from 1.00 m to a mean of 0.58 m (min 0.49 m), about 0.4 m, where Fresh needed about 0.2 m. See the grip capture. A pivot started mid-heel-kick can dip the hips by up to 0.30 m for a few frames.
  - A better long-term fix is a companion tool path raised for the 1.90 body (Compass/Forge design), or a lower heel kick in FieldRun. Either one lets these constants come back down.
### character_kit / opening.tscn (kit_ready=false)
- It's legacy. `character_kit.gd` `_claim_actions()` needs `presetbiped{chop,mine,carry}` clips. Only `Character1.glb` has them (`preset:biped:idle/run/walk/chop/mine/carry`), on the old `L_Hand`/`R_Hand`/`Spine02` rig named in `character1_sockets.json`.
- `Character1Fresh.glb` has none of them (`Idle`/`Run`/`Walk`/`FieldRun`, `Hand.L`/`Hand.R` rig), so the kit never bound on Fresh either.
- Retargeting won't help: the kit's sockets JSON names bones that don't exist in the Fresh/Coat A rig.
- Fix: revert `opening.gd:124` to `Character1.glb`, which restores the legacy scene as before, or gate the kit. Section 3 item 1 is corrected.
### Results (one run each, at this commit, after a fresh-clone-style clean `--import`)
- `qa_t06_companion.gd`: **15/15**. Grip error chop 1.1e-6 m and mine 1.2e-6 m. Pivot gap 0.45 mm and slip 0.12 mm (1088 samples). Sole penetration 0.63 mm. 18 chop and 3 mine contacts.
- `qa_t06_character_motion.gd`: **45/45**, exit 0, no script errors.
- One grip capture set at the game camera (ortho 13.0, live `field_opening.tscn`): companion at chop raise/contact and mine raise/contact. It's in evidence `<sha>/`.
- GLB unchanged (`7ea6e4b4…`), so `MODEL_SHA256` and both T06 pins stay as Forge set them.

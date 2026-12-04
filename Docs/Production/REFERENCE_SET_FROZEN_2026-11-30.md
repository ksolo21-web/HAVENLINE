# Frozen visual reference set (2026-11-30)

Policy ID: `havenline-reference-acceptance-2026-11-30`. Machine-readable copy: [REFERENCE_SET_FROZEN_2026-11-30.json](REFERENCE_SET_FROZEN_2026-11-30.json). This list is the definitive visual target for reference-sensitive scoring. **Kaleb merges this pull request.** Until he does, the list on `main` is not yet the frozen authority.

Kaleb, 2026-11-30, quoted exactly: *"The reference videos and images are on github to that we should be matching."* The earlier clause that the definitive file list was "to be finalized by Loom" is closed by this freeze.

Images and videos only. This pull request does not add `.glb`, `.fbx`, `.obj`, `.blend`, or paid/Meshy ZIPs.

**Follow-up (after Warden's pass of `1cac6d6e`).** The `file_classification` role-`target` rows for primary videos A and B now also carry `status: MISSING`, so a scorer cannot treat them as present. Survivors 2–4 are **1.90 m**, the same adult height as Character 1, per Kaleb: *"Make survivors 2-4 1.90 m, same as Character 1"*. This replaces 1.75 m. Meshy fronts, no-backpack rule, and sha256 targets are unchanged.


**Follow-up (PR #116, after Warden's audit of `1d7e0281`).** Twenty-two context JPEGs (10 under `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/**` and 12 under `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/`) were listed with role context but were not on the branch. They have been brought onto this branch as git LFS at those exact paths, with sha256 verified against the freeze list and a3420d98. They remain context, not scoring targets. The only entries still off-branch are the two MISSING primary videos A and B, which stay marked MISSING until Kaleb re-uploads them.

## 1. Frozen targets (score these)

Each row is a scoring target: path, sha256, character, and the dimension it governs. A review that needs a MISSING file stays BLOCKED for that dimension. Do not substitute.

| ID | Status | Path | sha256 | Character | Dimensions | Frame / pose |
|---|---|---|---|---|---|---|
| `C1-18617` | **present** | `Docs/Design/CharacterTurnarounds/2026-11-26/character-1-design-18617/sources/18617-original.jpg` | `d73c3860d5aca2cdf92a7c337c9a720acdda477c08f5b54dd1695dd7f312447c` | C1 / Coat A / player | silhouette, proportion, palette, face, hair, outfit | Front design still showing the bright blue coat, belt and hip pouch. The image is a chibi silhouette; the approved adaptation is 1.90 m adult proportions (source mesh 1.901645 m). Do not score the chibi body ratio as a literal target. |
| `C2-meshy-front` | **present** | `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C2/front.png` | `f5169be8a00dc9a298d46f7497a3d5778ba9fab871217d16cacb1774754296fa` | C2 | face, hair, outfit | Nov 27 Meshy front. Build at tall 1.90 m adult proportions, same as Character 1, with no backpack. |
| `C3-meshy-front` | **present** | `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C3/front.png` | `f36afabcd187ca4091f3900f0802a12cb1a81cdfc9ec979a62d0cf4575d88b4d` | C3 | face, hair, outfit | Nov 27 Meshy front. Build at tall 1.90 m adult proportions, same as Character 1, with no backpack. |
| `C4-meshy-front` | **present** | `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C4/front.png` | `c99c4c3e4aeefdae9a96a8967a1c83c629a4a45282b0d834b37b183cc15afab6` | C4 | face, hair, outfit | Nov 27 Meshy front. Build at tall 1.90 m adult proportions, same as Character 1, with no backpack. |
| `C2-C4-roster-fronts` | **present** | `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/Derived-roster-fronts.png` | `942d9c96a1babf240ef50c939ea1c090c829055af138e8609a8178b260f6460b` | C2, C3, C4 (group) | face, hair, outfit | Derived lineup of the same Nov 27 Meshy fronts. Same 1.90 m / no-backpack rule. Use the per-character front.png files if a lineup crop is ambiguous. |
| `lock-A-fishing-upgrade` | **present** | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/A-fishing-upgrade.mp4` | `82cfe255735a8c4cdc399b217777dddeb2d8e24922c10ca2209a823f4581f79b` | gameplay / field (source A sequence) | animation feel, camera, framing | Locked fishing-upgrade sequence. Compare at the shipped field game camera (see comparison_render_setup). |
| `lock-B-axe-upgrade` | **present** | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/B-axe-upgrade.mp4` | `23e9bccc761ec627aa05d0d46849db51c27701842cf8b7ac987255472235af4e` | gameplay / field (source B sequence) | animation feel, camera, framing | Locked axe-upgrade sequence. Compare at the shipped field game camera. |
| `lock-B-camp-purchase` | **present** | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/B-camp-purchase.mp4` | `140eedc57630289a93ebb6d18187802ac5c64ec206e2efee15d3f02116ebc760` | gameplay / field (source B sequence) | animation feel, camera, framing | Locked camp-purchase sequence. Compare at the shipped field game camera. |
| `T05-A-003.00` | **present** | `Docs/Production/T05/ReferenceFrames/A-003.00.png` | `1dc3c5c3572d49263c6eb8eb3116b44cd31fa17e2634caf1ed3b1a5860737b07` | gameplay / field (T05 still) | camera, framing, scene composition | Lossless still from primary video A at 3s (fishing family). Target for that instant only. Not a substitute for the missing primary videos' motion. |
| `T05-A-016.00` | **present** | `Docs/Production/T05/ReferenceFrames/A-016.00.png` | `3afe3c0fe64702894b7cac3a0d1b271cac0b2d60e87490063a1def7ee111d5ba` | gameplay / field (T05 still) | camera, framing, scene composition | Lossless still from primary video A at 16s (processing family). Target for that instant only. Not a substitute for the missing primary videos' motion. |
| `T05-B-006.00` | **present** | `Docs/Production/T05/ReferenceFrames/B-006.00.png` | `fd59dfe77a27d0e690954e473f680b62e7ee5c496dcd0e6fab3cacb1692b16ea` | gameplay / field (T05 still) | camera, framing, scene composition | Lossless still from primary video B at 6s (pads family). Target for that instant only. Not a substitute for the missing primary videos' motion. |
| `T05-B-008.00` | **present** | `Docs/Production/T05/ReferenceFrames/B-008.00.png` | `8544aee9feba9bdb5d3060ec8449bd2ba07f7ad4092c70599979120e3d09c65b` | gameplay / field (T05 still) | camera, framing, scene composition | Lossless still from primary video B at 8s (hearth family). Target for that instant only. Not a substitute for the missing primary videos' motion. |
| `T05-B-010.00` | **present** | `Docs/Production/T05/ReferenceFrames/B-010.00.png` | `10e434c1b949d18f76e9a510c8376895e4996413d7f8ae1b2f3df924aa848e8c` | gameplay / field (T05 still) | camera, framing, scene composition | Lossless still from primary video B at 10s (counters family). Target for that instant only. Not a substitute for the missing primary videos' motion. |
| `T05-B-028.00` | **present** | `Docs/Production/T05/ReferenceFrames/B-028.00.png` | `3e983101885a727eb32fcc0d132fcacf8be8c439d2dfefcb267b45326065ee18` | gameplay / field (T05 still) | camera, framing, scene composition | Lossless still from primary video B at 28s (resources family). Target for that instant only. Not a substitute for the missing primary videos' motion. |
| `T05-B-048.00` | **present** | `Docs/Production/T05/ReferenceFrames/B-048.00.png` | `ccf9a3160f5ead3d472f7540ac980aa60116de609b94954c4b880cf76d78a6dc` | gameplay / field (T05 still) | camera, framing, scene composition | Lossless still from primary video B at 48s (defense family). Target for that instant only. Not a substitute for the missing primary videos' motion. |
| `primary-video-A` | **MISSING** | `Docs/Design/ReferenceVideoLock/sources/Screen_Recording_20260817_124839_YouTube.mp4` | `62f7cfe644de3826cfdd6d91bc23c0ab8d9e4fde3e175c90f762e604547bb0ca` | gameplay / field (primary source A) | animation feel, camera, framing | Full primary recording A (fishing, food, crowds, helpers, reinvestment). Selected seek times are in reference-video-sources.json. Kaleb must re-upload this exact file. Do not substitute Field-Loop.mp4, the locked clips, or the T05 stills for motion scoring. |
| `primary-video-B` | **MISSING** | `Docs/Design/ReferenceVideoLock/sources/Screen_Recording_20260817_124510_YouTube.mp4` | `4c9051cbea6df0efa3e7288b13b6d17da46e857274869b0b43d2f96ff6cc79d2` | gameplay / field (primary source B) | animation feel, camera, framing | Full primary recording B (harvesting, hunting, camp, customer supply, defenses). Selected seek times are in reference-video-sources.json. Kaleb must re-upload this exact file. Do not substitute. |

### Character 1 (Coat A / player)

- Target file: `18617-original.jpg` at the canonical path above, sha256 `d73c3860d5aca2cdf92a7c337c9a720acdda477c08f5b54dd1695dd7f312447c` (211,049 bytes), verified from `c983e2fe` / `origin/art/character-1-2026-11-26` and `origin/alfred/c1-coatA-handfix-2026-11-30`.
- Kaleb: *"Character 1 is the Nov 26 bright blue 18617 look with belt and hip pouch."*
- **1.90 m adult proportions** are the approved adaptation of its chibi silhouette (source mesh 1.901645 m). Do not shrink to 1.75 m, and do not score the chibi body ratio as a literal target.
- The Nov 24 navy sheet and the navy/orange-trim C1 stills under `native-reference/Character1/` and `reference-style-01/selected/character-1-*` are **superseded**. They are not targets.
- Coat A colour: **18617 governs unless Kaleb rules otherwise.** Warden asked Kaleb separately about Coat A (royal blue, no trim) versus those navy/orange-trim stills. Until a different ruling, score colour and trim against 18617.

### Survivors C2–C4

- Face, hair and outfit: the Nov 27 Meshy fronts listed above (and the derived roster lineup).
- Kaleb: *"Use the Nov 27 Meshy faces and outfits but build characters 2-4 tall."* Combined with *"the tall characters 2-4 is what i want just without the backpacks."*
- Build at **tall 1.90 m** adult proportions, the same height as Character 1, **no backpacks**. Kaleb, 2026-11-30: *"Make survivors 2-4 1.90 m, same as Character 1."* This replaces the earlier 1.75 m height. The Nov 24 sheets and native-reference C2–C4 turnarounds are **proportion context only**.

### Animation / feel videos

- Locked sequences (present on this branch): A-fishing-upgrade, B-axe-upgrade, B-camp-purchase, hashes above.
- **MISSING primary videos A and B.** Intended filenames `Screen_Recording_20260817_124839_YouTube.mp4` (sha256 `62f7cfe644de3826cfdd6d91bc23c0ab8d9e4fde3e175c90f762e604547bb0ca`, 74,486,197 bytes, 1080×2520, 62.55 s) and `Screen_Recording_20260817_124510_YouTube.mp4` (sha256 `4c9051cbea6df0efa3e7288b13b6d17da46e857274869b0b43d2f96ff6cc79d2`, 74,298,526 bytes, 1080×2520, 58.76 s). They are named in `Docs/Design/ReferenceVideoLock/reference-video-sources.json` but exist only as hashes. They were not in any git branch tree, any git-lfs cache, or any file under `/workspace`, `/home/box`, or `/var/tmp` (searched by name, exact size, and LFS OID). **Kaleb must re-upload those exact files.** Do not substitute `Field-Loop.mp4`, stock footage, the locked clips, or the T05 stills for motion scoring.
- The T05 stills remain targets for their listed timestamps only.

## 2. Comparison render setup

Score implemented assets against the **shipped field game camera**, not a studio camera. Code citations are on `origin/alfred/t10-0108-save-regress-2026-11-30` at **301f835a** (the 0.10.8 field scene). That gameplay tree is not on `main` yet; the values below are read from it.

| Setting | Value | Citation |
|---|---|---|
| Scene | `HavenlineLevel1/field_opening.tscn` → `field_opening.gd` → `orbit_opening.gd` → `opening.gd` | `field_opening.tscn:1-6` |
| Projection | Orthographic (`Camera3D.PROJECTION_ORTHOGONAL`). There is no FOV. | `opening.gd:164-166` |
| Orthographic size | **13.0 m** on the short viewport axis at zoom 1.0 (`NORMAL_SPAN`). Pinch zoom, clamped 1–2×, sets `size = 13.0 / zoom_ratio` (6.5 m at 2×). | `opening.gd:166`; `orbit_camera.gd:3-5,17`; `qa_orbit_camera.gd:30,43` |
| Transform | Authored offset `Vector3(7, 11, 11)` from the actor, then `look_at(actor.position)`. | `opening.gd:26-27,169-170` |
| Depth fit | `fit_camera_depth()` may extend the offset along the view axis so the near plane clears foreground canopy (`FOREGROUND_CLEARANCE` 6.2 m) without changing the authored angle. | `orbit_opening.gd:64-76` |
| Follow | `field_camera.gd` keeps that fixed basis and translates the camera to compose the actor and nearby context. | `field_opening.gd:96-101`; `field_camera.gd:16-19,191-226` |
| Editor viewport | 1280×720, `canvas_items` / `expand`, `window/handheld/orientation=6` (landscape). **Not** the comparison size. | `project.godot:12-17` |
| Fold7 cover | Physical **1080×2520** (aspect 3:7). T04 uses logical 360×840, the same aspect. Primary videos A and B are 1080×2520. | `qa_field_camera_composition.gd:6-7`; `reference-video-sources.json`; T04 README:3,10 |
| Fold7 inner | Logical 492×546 in the T04 display list (aspect 492:546 = 1968:2184). | `qa_field_camera_composition.gd:6-7`; T04 README:3 |
| Internal buffer | At least **3840×2160** at render scale 1.0 when a 4K still is required. | `reference-video-sources.json` `device_policy`; T04 README:10 |

Gameplay and motion comparisons use this camera at size 13.0 (or 6.5 only when scoring the 2× pinch view), at Fold7 cover and inner aspects, plus the 4K internal buffer where required. Character design stills (18617, Meshy fronts) are compared in the reference's front pose with the approved height adaptation, and implemented assets also need an in-game-camera view. `capture_character1.gd` uses size 2.6 for a close-up tool (`:24`, `:61`) and restores 13.0 (`:94`); 2.6 is not the gameplay comparison size. Grip close-ups keep the in-game angle.

The reference recordings are portrait; the game is landscape. Recompose without stretching, per `Docs/Design/ReferenceVideoLock/REFERENCE_VIDEO_LOCK.md`.

## 3. HAND_TEST_SPEC §1a

The policy's rest-pose rule already says a pre-existing pair that **gets deeper** fails (`hand_reference.numeric_pass_criteria.new_intersections.rest_pose_exemption`). The candidate `HAND_TEST_SPEC` had allowed 0.1 mm of extra depth. That allowance is removed in [HAND_TEST_SPEC.md](HAND_TEST_SPEC.md) on this branch. Pre-existing pairs must not get deeper than their rest depth. The policy wins.

## 4. Folder classification (main and the v6 candidate)

Every `Docs/QA/**/Reference*` and `Docs/Design/**/reference*` folder on `main` (`172d3b56`) and the Coat A v6 candidate (`a3420d98`), plus folders this freeze adds. Roles: **target** (score it), **context** (supporting only), **superseded** (do not score against it).

| Folder | Role | Present on | Notes |
|---|---|---|---|
| `Docs/Design/CharacterTurnarounds/2026-11-26/character-1-design-18617/sources/` | target | main after this PR | Canonical C1 target 18617-original.jpg. |
| `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C2/` | target | candidate 301f835a / a3420d98; this PR adds front.png only | C2 Meshy front.png is the face/hair/outfit target. Do not add raw.glb or hood-corrected.glb (no model binaries in the public repo). |
| `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C3/` | target | candidate; this PR adds front.png only | C3 Meshy front.png target. No .glb. |
| `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C4/` | target | candidate; this PR adds front.png only | C4 Meshy front.png target. No .glb. |
| `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/` | target | candidate; this PR adds Derived-roster-fronts.png | Derived-roster-fronts.png is a group target for the same Meshy fronts. Other files in this folder stay off main if they are models or receipts. |
| `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/` | target | t10 / candidate; this PR adds the three mp4s | Locked A-fishing-upgrade, B-axe-upgrade, B-camp-purchase videos. |
| `Docs/Production/T05/ReferenceFrames/` | target | main | Seven stills extracted from primary A/B at listed timestamps. Target for those instants (camera/framing/scene). Not a motion substitute for the missing primary videos. |
| `Docs/Design/ReferenceVideoLock/` | context | main (docs and manifests only, before this PR) | Lock documents and reference-video-sources.json (hashes for MISSING primary A/B). |
| `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/` | context | t10 / candidate; this PR adds the nine jpg boards | Comparison stills (stock vs game, camera corrections, forest match, etc.). Context only, not scoring targets. |
| `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1/` | superseded | main | Navy coat with orange trim C1 turnarounds. Superseded by 18617. Context only if needed to explain the old look. |
| `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-bone-shape-excluded-on-repair/` | superseded | main | Earlier C1 framing repair stills of the navy/orange-trim look. |
| `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-collection-excluded-on-repair/` | superseded | main | Earlier C1 framing repair stills of the navy/orange-trim look. |
| `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/ (character-1-*)` | superseded | main | Nov 24 navy/orange-trim C1 selected stills. Not targets. |
| `Docs/Design/RenderArchive/2026-11-23/native-reference/Character2/` | context | main | Nov 23/24 C2 turnarounds. Proportion context only for the 1.90 m tall build. Face, hair and outfit come from the Nov 27 Meshy front. |
| `Docs/Design/RenderArchive/2026-11-23/native-reference/Character3/` | context | main | Proportion context only for C3. |
| `Docs/Design/RenderArchive/2026-11-23/native-reference/Character4/` | context | main | Proportion context only for C4. |
| `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/ (character-2/3/4-*)` | context | main | Nov 24 sheets for C2-C4. Proportion context only; not face/hair/outfit targets. |
| `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/inputs/` | context | main | Style input (user-style-reference.jpg) and related inputs. Not a character target. |
| `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/attempts/` | context | main | Generation attempts. Not targets. |
| `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/review-evidence/` | context | main | Review evidence, not the visual target (already excluded by the policy). |
| `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/ (other subfolders)` | context | main | History, provenance, prompts, delivery-status, identity, evidence. Not targets. |
| `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/References/` | context | candidate | Owner comparison boards (conveyor/material). Not C1 targets. |
| `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/Review/Player/` | context | candidate | In-game review captures of an earlier C1. Not targets. |
| `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/` | context | candidate | Earlier C1 motion stills/clips. Historical context, not the 18617 target. |
| `Docs/QA/Camp-Field-2026-11-27/References/Rigs/` | context | candidate | Rig inspection stills and ledgers. Not character visual targets. |
| `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Native-final-portraits/` | context | candidate | Native portraits. Not the Meshy-front outfit targets. |
| `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Native-neutral-portraits/` | context | candidate | Native portraits. Context only. |
| `Docs/QA/Camp-Field-2026-11-27/References/ (Iteration* and other stills)` | context | candidate | Camp-field iteration stills. Context / QA, not the frozen character targets. |
| `Docs/QA/Character-1-Fidelity-2026-11-26/References/` | context | candidate / alfred handfix | Holds a byte-identical copy of 18617-original.jpg. The canonical target path is the Design sources path above. |
| `Docs/QA/Field-Loop-2026-11-26/References/Locked-sequences/` | context | t10 / candidate | Duplicate copies of the three locked mp4s. Score the Design/ReferenceVideoLock copies. |
| `Docs/QA/Beta-T01-*/Reference/ and SelectedReference/` | context | candidate | QA copies of B-camp-purchase.mp4 and related review media. Not additional targets. |
| `Docs/QA/Beta-T04-Camera-2026-11-28/Reference/` | context | candidate | Camera review boards and owner inputs. Context for the comparison setup, not a character target. |
| `Docs/QA/Beta-T02-River-2026-11-28/Reference/` | context | candidate | QA reference folder for that review. |
| `Docs/QA/Beta-T03-Gates-2026-11-28/Reference/` | context | candidate | QA reference folder for that review. |
| `Docs/QA/Beta-T05-Station-Kit-2026-11-28/References/` | context | candidate | QA reference folder for that review. |
| `Docs/QA/Beta-T05-Wide-Receiver-2026-11-28/References/` | context | candidate | QA reference folder for that review. |
| `Docs/QA/Beta-T08-Inventory-2026-11-28/References/` | context | candidate | QA reference folder for that review. |
| `Docs/QA/Beta-T09-Harvesting-2026-11-28/References/ and Strict-reference-review/` | context | candidate | QA reference and review media for that task. |
| `Docs/QA/Beta-Conveyor-Owl-2026-11-28/References/` | context | candidate | QA reference folder. |
| `Docs/QA/Beta-Orbit-Ten-2026-11-27/Reference/` | context | candidate | QA reference folder. |
| `Docs/QA/Camp-Layout-2026-11-27/Conveyors/Reference/` | context | candidate | QA reference folder. |
| `Docs/QA/Camp-production-2026-11-26/Reference/` | context | candidate | QA reference folder. |
| `Docs/QA/Connected-Camp-2026-11-27/References/` | context | candidate | QA reference folder. |
| `Docs/QA/Grounded-Camp-2026-11-27/Workers/Reference/` | context | candidate | QA reference folder. |
| `Docs/QA/Level-1-Settlement-2026-11-26/References/` | context | candidate | QA reference folder. |
| `Docs/QA/Production-Floor-2026-11-27/References/` | context | candidate | QA reference folder. |
| `Docs/QA/Reference-Playtest-2026-11-26/` | context | candidate | Playtest captures and verification. Later QA captures are not visual targets unless this frozen list says so. |
| `Docs/RepositoryArchive/**/Reference*/` | context | main | Archived copies. Excluded from the visual target unless a file is named above. |

## 5. File classification (Warden hash list + this freeze)

Warden's inventory is `/workspace/havenline-audit/C1-coatA-v6-evidence/ref_media_sha256.tsv` (75 hashed files at `main` `172d3b56`, 41 at candidate `a3420d98`). Rows below include those files, the targets and context stills added here, and the two MISSING primaries. None of the 13 sha256 values already in the policy JSON (11 historical task receipts plus the two Meshy tool models) is a reference image or video; this table is the media list that was missing.


**Follow-up (PR #116, after Warden's audit of `1d7e0281`).** Twenty-two context JPEGs (10 under `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/**` and 12 under `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/`) were listed with role context but were not on the branch. They have been brought onto this branch as git LFS at those exact paths, with sha256 verified against the freeze list and a3420d98. They remain context, not scoring targets. The only entries still off-branch are the two MISSING primary videos A and B, which stay marked MISSING until Kaleb re-uploads them.

| In | Role | Bytes | sha256 | Path | Notes |
|---|---|---|---|---|---|
| MISSING | target, status MISSING | 74298526 | `4c9051cbea6df0efa3e7288b13b6d17da46e857274869b0b43d2f96ff6cc79d2` | `Docs/Design/ReferenceVideoLock/sources/Screen_Recording_20260817_124510_YouTube.mp4` | MISSING. Kaleb must re-upload this exact hash. Do not substitute. |
| MISSING | target, status MISSING | 74486197 | `62f7cfe644de3826cfdd6d91bc23c0ab8d9e4fde3e175c90f762e604547bb0ca` | `Docs/Design/ReferenceVideoLock/sources/Screen_Recording_20260817_124839_YouTube.mp4` | MISSING. Kaleb must re-upload this exact hash. Do not substitute. |
| this PR | target | 211049 | `d73c3860d5aca2cdf92a7c337c9a720acdda477c08f5b54dd1695dd7f312447c` | `Docs/Design/CharacterTurnarounds/2026-11-26/character-1-design-18617/sources/18617-original.jpg` | Canonical C1 18617 target. |
| candidate a3420d98 | target | 123187 | `82cfe255735a8c4cdc399b217777dddeb2d8e24922c10ca2209a823f4581f79b` | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/A-fishing-upgrade.mp4` | Locked sequence video. |
| candidate a3420d98 | target | 113889 | `23e9bccc761ec627aa05d0d46849db51c27701842cf8b7ac987255472235af4e` | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/B-axe-upgrade.mp4` | Locked sequence video. |
| candidate a3420d98 | target | 81117 | `140eedc57630289a93ebb6d18187802ac5c64ec206e2efee15d3f02116ebc760` | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/B-camp-purchase.mp4` | Locked sequence video. |
| main | target | 2301051 | `1dc3c5c3572d49263c6eb8eb3116b44cd31fa17e2634caf1ed3b1a5860737b07` | `Docs/Production/T05/ReferenceFrames/A-003.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| candidate a3420d98 | target | 2301051 | `1dc3c5c3572d49263c6eb8eb3116b44cd31fa17e2634caf1ed3b1a5860737b07` | `Docs/Production/T05/ReferenceFrames/A-003.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| main | target | 2394421 | `3afe3c0fe64702894b7cac3a0d1b271cac0b2d60e87490063a1def7ee111d5ba` | `Docs/Production/T05/ReferenceFrames/A-016.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| candidate a3420d98 | target | 2394421 | `3afe3c0fe64702894b7cac3a0d1b271cac0b2d60e87490063a1def7ee111d5ba` | `Docs/Production/T05/ReferenceFrames/A-016.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| main | target | 2606903 | `fd59dfe77a27d0e690954e473f680b62e7ee5c496dcd0e6fab3cacb1692b16ea` | `Docs/Production/T05/ReferenceFrames/B-006.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| candidate a3420d98 | target | 2606903 | `fd59dfe77a27d0e690954e473f680b62e7ee5c496dcd0e6fab3cacb1692b16ea` | `Docs/Production/T05/ReferenceFrames/B-006.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| main | target | 3492374 | `8544aee9feba9bdb5d3060ec8449bd2ba07f7ad4092c70599979120e3d09c65b` | `Docs/Production/T05/ReferenceFrames/B-008.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| candidate a3420d98 | target | 3492374 | `8544aee9feba9bdb5d3060ec8449bd2ba07f7ad4092c70599979120e3d09c65b` | `Docs/Production/T05/ReferenceFrames/B-008.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| main | target | 3579112 | `10e434c1b949d18f76e9a510c8376895e4996413d7f8ae1b2f3df924aa848e8c` | `Docs/Production/T05/ReferenceFrames/B-010.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| candidate a3420d98 | target | 3579112 | `10e434c1b949d18f76e9a510c8376895e4996413d7f8ae1b2f3df924aa848e8c` | `Docs/Production/T05/ReferenceFrames/B-010.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| main | target | 3721555 | `3e983101885a727eb32fcc0d132fcacf8be8c439d2dfefcb267b45326065ee18` | `Docs/Production/T05/ReferenceFrames/B-028.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| candidate a3420d98 | target | 3721555 | `3e983101885a727eb32fcc0d132fcacf8be8c439d2dfefcb267b45326065ee18` | `Docs/Production/T05/ReferenceFrames/B-028.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| main | target | 3873115 | `ccf9a3160f5ead3d472f7540ac980aa60116de609b94954c4b880cf76d78a6dc` | `Docs/Production/T05/ReferenceFrames/B-048.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| candidate a3420d98 | target | 3873115 | `ccf9a3160f5ead3d472f7540ac980aa60116de609b94954c4b880cf76d78a6dc` | `Docs/Production/T05/ReferenceFrames/B-048.00.png` | T05 still at a listed timestamp; not a motion substitute. |
| this PR | target | 376522 | `f5169be8a00dc9a298d46f7497a3d5778ba9fab871217d16cacb1774754296fa` | `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C2/front.png` | C2 Meshy front. |
| this PR | target | 379814 | `f36afabcd187ca4091f3900f0802a12cb1a81cdfc9ec979a62d0cf4575d88b4d` | `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C3/front.png` | C3 Meshy front. |
| this PR | target | 391990 | `c99c4c3e4aeefdae9a96a8967a1c83c629a4a45282b0d834b37b183cc15afab6` | `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C4/front.png` | C4 Meshy front. |
| this PR | target | 1616566 | `942d9c96a1babf240ef50c939ea1c090c829055af138e8609a8178b260f6460b` | `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/Derived-roster-fronts.png` | Derived C2-C4 Meshy lineup. |
| main | superseded | 1718172 | `345c20433f45654de02fd89ef7f537e9edabd214ee48f3af970fdada4e265dd1` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-1-cardinal.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 1734446 | `1f90b1c9b55622e91a6b4a5b03396580cc8ac30e8b295c5dbf8de62ad66a3b38` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-1-diagonal.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 1946901 | `0175908135b350222c77b0fd19ce420295e3c1778c2953fbf477e72331569d80` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-1-hands.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 403564 | `ab0d77e0e85ac1291e3af66ad30849ab2d37abbd75844ed8d5434d14b3451994` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-bone-shape-excluded-on-repair/Character1-000.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 411970 | `c734b1f948d3311f0d771792ba5d5080b71a1af5746c96680db758d68b0e276c` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-bone-shape-excluded-on-repair/Character1-045.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 404048 | `5d1b30c52d7b373cf1b60118618f55ddbe8ede9357511be296db482a5302ead8` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-bone-shape-excluded-on-repair/Character1-090.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 404183 | `acdd436aa7a86ea763a5f8c0075536241bcdd79f010360f09995fba7ff79ec47` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-bone-shape-excluded-on-repair/Character1-135.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 405951 | `837a0d8e9f519ed02d8bde8b45b85e26c356a804aef19c7db29020767f024683` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-bone-shape-excluded-on-repair/Character1-180.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 408638 | `6db96847bc950ab699ad891f5a33382908d8cf3a87ba8b56f150396135e5613a` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-bone-shape-excluded-on-repair/Character1-225.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 393467 | `eb45996fdb018ae69ce0da30cf298c2683639209ad8b9bf87c20e631b33f82e6` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-bone-shape-excluded-on-repair/Character1-270.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 403564 | `60dc71b707082976741f278f1da8e21af7ec3fe0f6e92c2031b644dc5de289f4` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-collection-excluded-on-repair/Character1-000.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 411970 | `6f5d9cea8ae7f253491f0a5047c12f368603812e0e7c4b76fef38a9bfcf5a6e5` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-collection-excluded-on-repair/Character1-045.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 404048 | `eaef055ae7abafdea0963529098a5cb25a32d43088f2af928404f354c7bf8c7e` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-collection-excluded-on-repair/Character1-090.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 404183 | `61cf971d0272b85b086364b44b82050851e0b71aa2022c1d50d3e060b5e219ed` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-collection-excluded-on-repair/Character1-135.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 405951 | `7e7a0ab86e793af56d8e648bf82200e119d04daeb9f5e370d445a3f24ff49eca` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-collection-excluded-on-repair/Character1-180.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 408638 | `65fc589e26762a488fc1b45fd0c4da5a564cd539c153efa00cd41edc5b566521` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-collection-excluded-on-repair/Character1-225.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 393467 | `72452c4109a4e45427e5f3f7252af35430a3533d4c3ba99766c0744d4ea9f60b` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-collection-excluded-on-repair/Character1-270.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 387887 | `ff2b329ca2790112700c0a4386eeea33e5cf66194ededebae1de4a118790099d` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-initial-framing-hidden-collection-excluded-on-repair/Character1-315.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 3823974 | `29da8ee80b7e186f059372a4202fe059caa29fa34558faa34a439a490848839a` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1-native-eight-view.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 561913 | `44d4519e8728ef595891fa767ed3db67ba50a9e2a16c34fe2a3077394c53cda7` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1/Character1-000.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 568038 | `f431152fc327b0a13bbd56ba23a04094833778b148f4a3ea052ec783221707a0` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1/Character1-045.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 524033 | `9462ab87f92220c92d2a3fe7f36b845b4eb80b2827af81e044542e4187f3c654` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1/Character1-090.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 547178 | `eab84bd1f5af28c18e31a624ece4f082ca53a1f9a57fb4b0bf33fbcf8183d85c` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1/Character1-135.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 551225 | `0fe26d2515c87a275ba89d5e7c622b58be1ae7997768e69259a4bd566ae20ab4` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1/Character1-180.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 557268 | `6d549ba00af0efc3065444db902319880590267eb3222c6fcf3eaf1eab5f302f` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1/Character1-225.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 511661 | `850fd191582ba0e05d100116565445c82b61b646fdbfd62272c00d4f1750859e` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1/Character1-270.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 538829 | `23174eedc92fee34f6e175ac28946a0d1bd873d9fc32eac895fabf718788091e` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1/Character1-315.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | superseded | 802439 | `289ea10bcefd1bde7cd930db5f670cd16f12557d50ee8217f61bd4b2116eff24` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character1/Character1-head-front.png` | Navy / orange-trim C1 still. Superseded by 18617. |
| main | context | 150185 | `2a364995e105e8ceebad7b5c80db753f8220e1bce697b1405ae3a4afe02aaf13` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/inputs/user-style-reference.jpg` | Style input, not a character target. |
| main | context | 1757412 | `e684a4cde6a6b438463aec957f7355aa1d45e2f15ab755b7052b36c2b2182214` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-2-cardinal.png` | Nov 24 sheet; proportion context only. |
| main | context | 1798894 | `b02d572542e61fee89d337f12fc3e9e41ad8ba8abe1f32cd40c973f1c5e8d980` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-2-diagonal.png` | Nov 24 sheet; proportion context only. |
| main | context | 1818704 | `9f11aa80f9ccd9b5475fe10e89a8c0c555ee37298813fd4a7839a29385095875` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-2-hands.png` | Nov 24 sheet; proportion context only. |
| main | context | 1782944 | `2418a3fe2596d3faa2b6cbaad37a202b2256a50ec45af011ef5b8f6fbac11ec0` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-3-cardinal.png` | Nov 24 sheet; proportion context only. |
| main | context | 1828002 | `518967a3c7cfc71d3ba15af288d3b5e16f73fac6678062ca6a2e7cfd5318d00f` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-3-diagonal.png` | Nov 24 sheet; proportion context only. |
| main | context | 1671211 | `b67c9dc5f4b0ff6d5a4cb995e8e44ce2f33c386cdf8bc69b78bcf12255f6e3ff` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-3-hands.png` | Nov 24 sheet; proportion context only. |
| main | context | 1755121 | `c80701149f7648f2933f81082927ea6b3d3f8faed9eff0e65561042963c67c1c` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-4-cardinal.png` | Nov 24 sheet; proportion context only. |
| main | context | 1823405 | `dcf452c520d1bcdbee56c22fed0283b03b8ebf126f0b17288beaba475e471b15` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-4-diagonal.png` | Nov 24 sheet; proportion context only. |
| main | context | 1805686 | `51c84942dfe81d5d528ca71fc71b7910da62356ec3bdbedecd72e145e1737081` | `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-4-hands.png` | Nov 24 sheet; proportion context only. |
| candidate a3420d98 | context | 194384 | `a5f138ee5b5f49f197fadac13e1c246fd31dceec929919eec54f48191c0ada5f` | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Approved-stock-vs-final-game.jpg` | Field-loop comparison board. |
| candidate a3420d98 | context | 194797 | `06e209521379a5007567912ce8056e427bdd2cd2d932e39a8ffbf36bc319b783` | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Approved-stock-vs-game.jpg` | Field-loop comparison board. |
| candidate a3420d98 | context | 230119 | `ef5cf821298752301afe750a581dbfb0ebbeacc9c5b025dce300c425458a2567` | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Continuous-field-camera.jpg` | Field-loop comparison board. |
| candidate a3420d98 | context | 197429 | `a4a4f212b023883b2e8120a374905d6e6d3ece57b18d7cd21412fdebd30601b0` | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Field-camera-corrections.jpg` | Field-loop comparison board. |
| candidate a3420d98 | context | 68565 | `063b02cb6333c6fd9acaa5dcf3b1b1b351ab1124aa96be8f67c76ce98008e2f2` | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Forest-match.jpg` | Field-loop comparison board. |
| candidate a3420d98 | context | 160834 | `502539c9f0e93c123fa57fd093069eb36e6af1b61c9f2f984c8aaf2c8b7bfa89` | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Frozen-earned-stock-portrait.jpg` | Field-loop comparison board. |
| candidate a3420d98 | context | 225554 | `2006fc63f55e195c8bdae547e14228c56967280cb6fa5735494b0d8c3b9a6843` | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-B-field-and-stock.jpg` | Field-loop comparison board. |
| candidate a3420d98 | context | 224077 | `0663a0cf71ec2e2a6a40d60c7416b1bbeb0e421f7828d3a102398669f0903df3` | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Reference-vs-earned-hearth.jpg` | Field-loop comparison board. |
| candidate a3420d98 | context | 334527 | `fb1220179bc462d6556d53b81fea1d457585d41bad7b657469d4929745109f0e` | `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Reference-vs-final-game.jpg` | Field-loop comparison board. |
| main | context | 3770132 | `9edb6332f8816e803a362ff58f3aabebba4a833c33b16469778a060fd3f3207b` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character2-native-eight-view.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 533956 | `a51abe31416c6da0863af078c3e3c843eb8a5d89666a893a94734a7b382579fd` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character2/Character2-000.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 549320 | `90f7309a526b320cdb14f984b031070294a392ff08fa95f303fba62cc61111e1` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character2/Character2-045.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 507150 | `530b4233f1e836af3f333cc573f978f521f57da47a47f705b6729ef8829f3de5` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character2/Character2-090.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 526879 | `463488a00fd9078a3a547bf862be40aa8bc7916210f0d17c3280da195f216adc` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character2/Character2-135.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 531748 | `b32204f75636d0c6165d68294ecde808249e83d554aec8cd1c3de3d4693f8ede` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character2/Character2-180.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 544079 | `c9bb9dbea344ac4e5d1bcf0370194c6ec81337862577847020cd4e172f098a2a` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character2/Character2-225.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 495125 | `93bc9caa927eabe684c0c16330041805c6c5a853758ac4717fb2d146cce6dd6a` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character2/Character2-270.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 517247 | `f92f529889ec45d5a2133b8cc6ac4ca60052d6c367ddb66f0236743a8355961e` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character2/Character2-315.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 748545 | `73f0c8d18aea68bb931dde1fb16ca9d1fedc2ef4fa4179739dc7c72965648aa8` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character2/Character2-head-front.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 3808090 | `beb41a5c54d559e7b70b9eec8c93a2f5afd106c2d2ba39af5e0f3d0b27092b84` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character3-native-eight-view.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 541718 | `fbcd18d840367fd91c4baf7c7ad47e1f6ed0e70b0c1691ce490ea31a9a445983` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character3/Character3-000.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 559855 | `2d92f8b0fc9f11b25b1773742400d492bfc99c6788631971f1638350b9a4a45f` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character3/Character3-045.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 519847 | `c6db2b01d9fdf6fe70c97546fdd8c3688cc25965a4b8a5115b198430c4db501e` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character3/Character3-090.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 537017 | `14b292f5893f99cff0fe754302685f46db563df1d71c220a4d7a36169bd8e497` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character3/Character3-135.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 534978 | `fe334e8f42af50a7ef0211106d8e24914cc505f5f6174832987ca3f6b9319076` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character3/Character3-180.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 546335 | `04d3508e449368789c83e47b304c06891e4eef18cd5d4b2606cebfe490138a5c` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character3/Character3-225.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 506384 | `b79f8cbeb27dd66b821cb8f6b1e3b0801890f8902b45cc6842bf114cd4d1230c` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character3/Character3-270.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 529569 | `c18c2bb06536dfb1d202c863fcb030240b5de7b548bd3210f0868953d1632bf2` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character3/Character3-315.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 797007 | `64c2bfc463cb6d94a51b41583ba9ac0fe3dd7e19c7a65e387b386d4183523e2b` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character3/Character3-head-front.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 3870999 | `a8933c1ebd2b578ba28625cc62976da572ea92501d2935aa00336f711673d8c0` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character4-native-eight-view.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 544138 | `595c6f94e587d59fe05610c76e74b0c76dfb27de5ebf266dc8d80b581765e55a` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character4/Character4-000.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 560445 | `ae313d084799248b7847755a3bf770b00510685939b7d5f2bed23df4367cbd30` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character4/Character4-045.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 518344 | `d02d79895a19321f48f4ab504dd6d07bcab460d0e1c582bbac4624b926783788` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character4/Character4-090.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 538236 | `867a8831eac210d171d17eb97b8b767ade2735f71775d70accc259bb9e37a0ac` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character4/Character4-135.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 538534 | `7c97a3c807ef813f61a862873fa655fbdd056a3f3b867198e1b6ec441c0ddbd7` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character4/Character4-180.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 547869 | `6f14248e2b00b7d2c8b4bf69ce833bb2d5b0ed0aed39edc5a3aacc2692713502` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character4/Character4-225.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 504117 | `e7ae22fd009bfcb979eace8d7481c66c4246514eb73c1e9f73f94c6f5d94b55b` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character4/Character4-270.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 528631 | `9631649d62d5c908b99c3f7184fb52567a1737421c96f7b9c90f4d171e87bd23` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character4/Character4-315.png` | Nov 23/24 turnaround; proportion context only. |
| main | context | 765057 | `be41d4320bef13620b1cc7dceb18d398d43e800acbd475aea647c61a95f5dc69` | `Docs/Design/RenderArchive/2026-11-23/native-reference/Character4/Character4-head-front.png` | Nov 23/24 turnaround; proportion context only. |
| PR #116 follow-up | context | 152521 | `41868ee0edce0fef2031fb448ba68bc742ed4ff2f6b1d5e93248d9bba87ae2f6` | `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/References/Conveyor-comparison.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 101087 | `67138a4917a74abb0e2a90ea016a75b18c64c032d8f34b484dffcbbd332d41be` | `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/References/Material-comparison.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 129287 | `70bf9bd55cbcb111fde92e0c5162986def179a1512e4c03d238ca935d02a5b46` | `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/Review/Player/Axe-after-gate-1x.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 118557 | `10c660d3e3dbef81209a94a09521ac78545ec036f51a7952df60dce09b4fde50` | `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/Review/Player/Axe-after-gate-2x.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 135201 | `438ba5be05234944e203b2770bf5b4946c52ee1fc97d3402419f033d7f972be0` | `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/Review/Player/Player-axe-at-quarry-1x.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 125617 | `44e28b88acb24a5a30b5be6b31bda026c978f9c8dd456e53cbcd2d69bcaec6ce` | `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/Review/Player/Player-axe-at-quarry-2x.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 134514 | `d395aa2faae6b7c6834df39612a64871f548fc67bf4bead2e86e608c30c90f1f` | `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/Review/Player/Player-axe-first-stone-impact-1x.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 119036 | `14120b4e7e4309051856059746f0e4c647edeab3a20e7fa48daeedcecd5c4545` | `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/Review/Player/Player-axe-first-stone-impact-2x.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 139990 | `ebc5db0795f938fbdc522027b2dd3454bacff3954597388192b51d00186a13f0` | `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/Review/Player/Safe-camp-return-1x.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 87928 | `bc893e6d89a3dfb7e266a345c6371caa9d8b3814aa48f593bbd7716912821c6b` | `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/Review/Player/Safe-camp-return-2x.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 55987 | `4d0676d4887865ebcc548480c74e1e2f66a2fe12e85a35498a2c3fcffd1c44bb` | `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/Complete-medial-tab-regions.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 247357 | `bc3e71d770f0826566fc23c8e4946bf258edb29ca25c03a94278215486d7d364` | `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/FieldRun-legs.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 328041 | `0e560b8284f56c0717fa338c06937042ae23448350dd49c2bc5394e7f7e3da56` | `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/FieldRun-side-ground.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 433628 | `074fe387e942cfceec733535509d0e66088b79fd6519bc10b31e32a7bc0812cf` | `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/FieldRun.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 86908 | `8bb986d593e7cbe3d47a09f70a8dd9ddd977631265b43d4de46d05071427af3b` | `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/Flagged-boot-details.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 139506 | `182af7c0503eb1952aaf37c1ba98fbb1b3401a4052f0136d57cfd7469a69baa9` | `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/Idle-legs.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 421909 | `af5d493b7255664b391dd07c647f81eceb63e9fdbd87f3ce0e0e1501230fc93a` | `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/Idle.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 96661 | `9ea31d38558552a3d65ac85ecabbc82f2f86b1bc2224937f2cb3d9d07f3170bd` | `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/Original-surface-witnesses.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 250374 | `61fa70be2b2ad0284820136e17958e597455705ee9ec8b14cdc72e789adbdb33` | `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/Run-legs.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 429719 | `f0c4dc7e239673f35f73e8a878534ad309697d99d4e4cc3c68da39ea8896ca56` | `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/Run.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 216337 | `5e89ca3714d9becfa253787ff912260970698d6189141bc87441a8e94285e96a` | `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/Walk-legs.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |
| PR #116 follow-up | context | 429613 | `470642f1e491620def6d78380c231e2e77a12e42b122614eea353c3a9e45846e` | `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Character1-original-clips/Walk.jpg` | QA / earlier-C1 review media. Brought onto this branch as LFS from a3420d98. |

## 6. Open questions for Kaleb

1. **Re-upload primary videos A and B** at the hashes and sizes in §1. Until they are in the repository, motion scoring against those full recordings stays BLOCKED. The locked clips and T05 stills do not replace them.
2. **Coat A colour.** 18617 (bright blue, belt and hip pouch) is the target unless you rule otherwise. Warden noted that some earlier stills show a navy coat with orange trim, and the current Coat A build is royal blue with no trim. Please confirm if 18617 remains the colour/trim target.


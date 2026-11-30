# Havenline reference acceptance — current forward standard

Policy ID: `havenline-reference-acceptance-2026-11-30`. The machine-readable authority is [REFERENCE_ACCEPTANCE_POLICY.json](REFERENCE_ACCEPTANCE_POLICY.json).

That policy ID is already the authority on `main`, merged in [PR #111](https://github.com/ksolo21-web/HAVENLINE/pull/111) as `f07bfef30e0fb6fbd160a6b817bc1a7e7742c7ee`. This wording follow-up keeps the same policy ID and does not change any score floor. Kaleb decides whether this wording follow-up merges. Until it merges, the already-merged 2026-11-30 text on `main` remains the authority. It does not revive `havenline-reference-acceptance-2026-11-27`.

Effective 2026-11-30. The 2026-11-27 tightening of the final reference-match standard, approved by Kaleb after the task-plan/reference audit, is unchanged except for the owner-approved adaptations recorded under [Decisions, 2026-11-30](#decisions-2026-11-30). This standard applies to new reviews, changed candidates and reapprovals across the full authentic T01–T70 plan. T71–T80 still have no authentic task definitions and cannot be approved.

## Acceptance rules

| Review scope | Required result |
|---|---|
| Interim checkpoint | Scores at least 9.5 may document progress. The result cannot close a reference-sensitive task, authorize integration or become final approval. Remaining work stays explicit. |
| Final reference-sensitive comparison | Every applicable dimension at least 9.9, unrounded, with complete evidence. |
| Existing final visual/reference gates | Keep the stronger exact-10 rules. Under the existing whole-frame fidelity and shipping policies, every mandatory dimension for C1, C2, C3, C4, C5 and C11 must equal 10.0. |
| Other mandatory specialist dimensions | At least 9.5 unless a named requirement is stronger. A matched-reference dimension in another specialist review still requires at least 9.9. |
| Concrete functional, security, performance, audio, device and ownership requirements | Every applicable mandatory check passes using the required evidence. Scores cannot compensate for a failed check. |
| Missing or unreviewed evidence | BLOCKED for approval. Never assign a passing score to an untested area. |

The strongest applicable requirement controls. The 9.9 floor does not lower the [whole-frame fidelity standard](REFERENCE_FIDELITY_STANDARD.json), [shipping visual policy](SHIPPING_VISUAL_APPROVAL_POLICY.json), [material/style lock](REFERENCE_STYLE_LOCK.json), or any other stricter requirement. There is no averaging or upward rounding. Each required dimension is evaluated separately; missing, extra, duplicated, boolean, nonnumeric, nonfinite or out-of-range score data is rejected by the applicable validator.

A review score is a judgment, not a measured percentage of visual similarity. Exact 10 means every required comparison passed across the complete inspected scope, with zero known unapproved deviations from the agreed references and explicit owner-approved adaptations. It is not a claim of mathematically identical pixels or a guarantee that a later defect cannot emerge. A newly discovered defect reopens the affected approval.

## The source of truth for each feature

Before building or reviewing, the task packet identifies the exact primary video source and relevant time ranges, the selected GitHub render commit/path/hash, and any explicit owner-approved adaptation. Use the [T01–T80 crosswalk](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md) and [render catalogue](ReferenceRefresh/2026-11-27/RENDER_CATALOGUE.md) to locate the evidence. Historical alternatives are not interchangeable with the selected design.

Kaleb's explicit changes control the features they name. Resolve a conflict between a video, selected render and later instruction in the task's decision record before treating it as a requirement. An unseen rear surface, inferred recipe or proposed upgrade must be labeled as authored design; it cannot be described as observed reference evidence. Do not invent numeric tolerances or timings from edited footage. Measure what the source actually establishes and record uncertainty.

Repeat comparisons against the frozen approved reference, including after integration. This catches cumulative drift across revisions. A comparison only with the immediately preceding build does not establish reference conformance.

The visual target for scoring is the reference videos and images in this GitHub repository. See [§6. Visual target](#6-visual-target). Kaleb, 2026-11-30, quoted exactly: "The reference videos and images are on github to that we should be matching." The definitive file list is frozen in [REFERENCE_SET_FROZEN_2026-11-30.md](REFERENCE_SET_FROZEN_2026-11-30.md).

## Decisions, 2026-11-30

These are owner-approved adaptations. They control the features they name. Score floors, exact-10 visual gates, evidence rules and other dimensions are unchanged.

### Changelog

1. **Character heights.** The player (Character 1 / Coat A) is 1.90 m. Hired survivors and companions 2–4 are also 1.90 m, the same adult height as Character 1. Earlier the same day Kaleb said the survivors could be shorter; that 1.75 m direction is replaced by his later ruling, quoted exactly: "Make survivors 2-4 1.90 m, same as Character 1". Kaleb also confirmed the 1.90 m player height to Warden directly the same day.
2. **Hand reference.** The required closed-hand reference is the contact-limited fist (`fist_cf`), where the fingers close until first contact and stop. It replaces the strict full fist. Source: Kaleb confirmed this to Warden directly, 2026-11-30. Warden's stated expectation, which this policy encodes, was: "fingers stop at first contact with no penetration, a near-zero gap at the contact, and no stretch regression compared with the rest pose." The numeric `fist_cf` floors were confirmed by Warden on 2026-11-30 (see §2).
3. **Tool grips.** Grips are scored on natural seating at contact. A full wrap is not required. Source: Kaleb, 2026-11-30: "The hand probably will not fully wrap around it but nether will a human hand it its to big. it just have to look natural and function properly." Machine floors were confirmed by Warden on 2026-11-30 (see §3).
4. **Tool models.** Use Kaleb's Meshy tool models exactly as he authored them, with no thinning or re-thickening by the team. Source, Kaleb, 2026-11-30, quoted exactly: "Also do use the really thin handle tools. i have them exactly the way i want them and they are on Meshy. The hand probably will not fully wrap around it but nether will a human hand it its to big. it just have to look natural and function properly." Resolved on 2026-11-30 by Kaleb's answered card in Alfred's chat: "My Meshy tools exactly as I made them." Loom's `axe-thin-grip.glb` is not a Kaleb Meshy file and is not to be used.
5. **Carry crate.** The chin-based hold rule from commit `41e3494896614c16a4a0a36cec6745c5ba5677aa` (`Docs/Design/carry-crate-spec.md` on `compass/carry-crate-spec-2026-11-30`) is folded into this policy.
6. **Warden confirmation, 2026-11-30 (revision r2).** Warden confirmed the `fist_cf` machine floors, added a 1.0 mm maximum contact gap, and added matching grip machine floors. The `model_binaries_in_public_repo` key that appeared in revision r1 is removed from this policy and this standard for lack of a Kaleb quote in the decisions log. Leaving that rule out of the policy is intentional; Alfred holds it as a standing team rule for the repo, but it is not a cited policy requirement here.
7. **Signoff template.** `Docs/Production/FINAL_VISUAL_SIGNOFF_TEMPLATE.json` now names policy ID `havenline-reference-acceptance-2026-11-30`. Dated 2026-11-27 freeze and binding snapshots are left unedited.
8. **Wording follow-up (this revision, after PR #111).** Score floors are unchanged. Stretch is named **UV stretch p99 (texture-space distortion), `fist_cf` ≤ rest pose on the same mesh**; edge-length ratio is 1.0 at rest by definition and is not used. The 1.0 mm contact-gap mapping is named. Both scorer scripts are named. The Scoring tool and pickaxe scoring tool are set to `axe-meshy.glb` and `pickaxe-meshy.glb`, identified by Loom against Kaleb's Meshy tasks; the first-add commit is `dc2c7a2f`, not `73d79cb5`. Meshy tools must be used unmodified at a uniform scale (all three axes equal to within 0.1%). The visual target is the reference videos and images in this GitHub repository, with the definitive list frozen in [REFERENCE_SET_FROZEN_2026-11-30.md](REFERENCE_SET_FROZEN_2026-11-30.md).

### 1. Canonical heights

- **Player (Character 1 / Coat A): 1.90 m.** Use the source mesh at its measured height of **1.901645 m**. Do not apply a normalization shrink (including ×0.920257 down to 1.75 m). This 1.90 m adult height is the approved adaptation of the chibi silhouette in the C1 target `18617-original.jpg` (see [§6](#6-visual-target)).
- **Hired survivors and companions 2–4: 1.90 m**, the same adult height as Character 1. Face, hair and outfit come from the Nov 27 Meshy fronts; they are built tall at 1.90 m with no backpacks. The Nov 24 sheets are proportion context only. `HavenlineLevel1/layout.json` still has `actor_height` 1.75 pending a Forge change; that literal is not the policy height.

Wrong character proportions or scale remain a rejection cause. A Coat A body scaled to 1.75 m fails. Survivors or companions 2–4 presented at 1.75 m fail.

### 2. Hand reference — contact-limited fist (`fist_cf`)

The closed-hand reference is the contact-limited fist (`fist_cf`): the fingers close until first contact and stop. This **replaces** the strict full fist (including the earlier 80–95° reference fist used as a hard close).

**Pass, qualitative (Warden, confirmed by Kaleb, 2026-11-30):**

- no finger-on-finger or finger-on-palm penetration;
- a near-zero gap at the contact;
- no stretch regression against the rest pose.

**Measurement method and tools.** The 2026-11-27 standard published no intersection-count, penetration-depth, or stretch-p99 pass numbers. Reviews reuse the measurement method already used on the Coat A hand-fix evidence. Two scripts implement that method. Neither is committed on `origin/main`; do not invent a repo path for them. Until they are added to the repo, cite these box paths:

- `/workspace/warden-c1v4m/measure.py` — GLB contents and inventory only. It does not measure intersection, penetration, contact gap, or stretch.
- `/workspace/warden-c1v4m/v6-prestage/score_hands.py` — non-adjacent triangle–triangle intersection counts per hand (left and right), penetration depth in millimetres at 0.1 mm resolution, **UV stretch p99 (texture-space distortion)**, and contact gap (closest distance from each finger pad to the surface it contacts). Same Coat A method.

The `fist_cf` search tolerance used to *generate* a contact-limited pose is not itself a pass floor.

**Numeric pass criteria — confirmed by Warden, 2026-11-30 (floors unchanged):**

- **0 new intersections.** Pre-existing rest-pose intersections are exempt only if they are listed by triangle pair and get no deeper in the pose. Any intersection that appears only in the closed pose, or a rest-pose pair that gets deeper, fails. Measured with `score_hands.py`.
- **0 mm new penetration**, measured at 0.1 mm resolution with `score_hands.py`.
- **UV stretch p99 (texture-space distortion)** for `fist_cf` must be no higher than the rest-pose UV stretch p99 on the same mesh. Edge-length ratio is 1.0 at rest by definition, so it is not used as the stretch metric. If the UV-stretch floor proves physically unreachable for a closed hand, changing it is Kaleb's call only, not Warden's or the artist's.
- **Maximum contact gap of 1.0 mm**, measured as the closest distance from each finger pad to the surface it contacts, with `score_hands.py`. Without this floor, a finger hovering a few millimetres away would pass as contact. Mapping, matching Warden's `score_hands.py` `contact_faces`: the thumb tip pad closes onto the nearest of the palm, index, or middle; the index, middle, ring, and pinky tip pads close onto the nearest of the palm or thumb.

### 3. Tool grips — natural seating at contact

Score tool grips on natural seating at contact. The palm and fingers sit on the real handle and stop at contact. There must be no clipping (penetration into the handle) and no floating (a visible gap between hand and handle). A full wrap is **not** required. A naturally seated contact that does not fully encircle a thick or thin handle does not fail on that account.

Grip scoring binds to the Scoring tool and pickaxe scoring tool in §4, at the uniform in-game scale Forge ships. The 1.0 mm palm-and-pad clearance is meaningless unless that file, scale, and handle diameter are the ones actually equipped.

**Machine floors — confirmed by Warden, 2026-11-30 (floors unchanged):**

- **0 mm penetration** into the handle, measured at 0.1 mm resolution with `score_hands.py`.
- The palm and each finger pad facing the handle must be within **1.0 mm** of it (closest distance), measured with `score_hands.py`.
- Close-up renders at the in-game camera are also required.

### 4. Tool models — authored Meshy handles

Use Kaleb's Meshy tool models exactly as he authored them, with no thinning or re-thickening by the team. Resolved on 2026-11-30 by Kaleb's answered card in Alfred's chat: **"My Meshy tools exactly as I made them."** Loom's `HavenlineLevel1/assets/tools/axe-thin-grip.glb` is **not** to be used. That file is Loom's 32–38 mm thinned derivative, committed in `6d35d68b` on `alfred/c1-coatA-handfix-2026-11-30`; it is not a Kaleb Meshy file.

Kaleb's exact earlier wording, 2026-11-30: "Also do use the really thin handle tools. i have them exactly the way i want them and they are on Meshy. The hand probably will not fully wrap around it but nether will a human hand it its to big. it just have to look natural and function properly."

**Scoring tool (axe):** `HavenlineLevel1/assets/tools/axe-meshy.glb`, sha256 `a7f2d7f194c06fdabbdae917ae1d6d1cd620958ddcbc63a4d32967f253527064`, first added in `dc2c7a2f0080690345adba29286aaf76052d4b9a` (the same blob was later also present in `73d79cb5`; `dc2c7a2f` is the first add). Meshy task ID `01a21601-1898-7299-b6d5-634e13ed2728`. Identified by Loom against Kaleb's Meshy tasks.

**Pickaxe scoring tool:** `HavenlineLevel1/assets/tools/pickaxe-meshy.glb`, sha256 `bd7ee0799346d61c22d6ff54ba7c5a03305616c0c32ac19c7d3c1534b6f1c623`, first added in the same commit `dc2c7a2f`. Meshy task ID `01a21601-1254-714f-9a2b-ed492f320b80`. Identified by Loom against Kaleb's Meshy tasks.

**Uniform scale (pass/fail).** Meshy tools must be used unmodified at a **uniform** scale, with no non-uniform squash. Let sx, sy, and sz be the absolute values of the three node-scale axes applied to the tool. The tool **fails** if max(sx, sy, sz) / min(sx, sy, sz) > 1.001 — that is, if any two axes are not equal to within 0.1%. The in-game scale itself is **TBD by Forge wiring**; grip scoring binds to the Meshy files at the uniform scale Forge ships.

The current `weapon_orbit.gd` scale on the 0.10.8 / T10 branches (`origin/alfred/t10-0108-save-regress-2026-11-30`, and the same literals on `origin/review/t10-playground-feedback-2026-11-30` and `origin/alfred/t10-0107-fixes-2026-11-30`) **fails** this rule and is being replaced by Forge. The source literals are `const AXE_SCALE := Vector3(.68, .74, .42)` and `const PICK_SCALE := Vector3(.64, .83, .50)`. Loom reported the current axe scale as `(0.686, 0.747, 0.424)`; that exact triple does not appear in the source, which writes `.68, .74, .42`. Either set fails the 0.1% uniform-scale test by a wide margin.

**What the game currently equips** (same T10 / 0.10.8 branches; not yet the scoring files at a uniform scale):

- `weapon_orbit.gd` preloads `axe-field-grip.glb` and `pickaxe-meshy.glb` and applies the non-uniform `AXE_SCALE` / `PICK_SCALE` above.
- `character_kit.gd` preloads the T09 generated `axe.glb` and `pickaxe.glb`, and scales held tools uniformly with `scale := 0.95 / 0.70` (×1.357).
- `axe-meshy.glb` is not referenced in game code yet. Forge is wiring in the Meshy tools.

**Measured length and grip-region diameter** (Compass, model space, on the files at `HavenlineLevel1/assets/tools/`; those GLBs are not on current `main`). Overall length is the Y AABB extent (shaft axis). For the T09 tools, grip diameter is the nearly constant shaft diameter in the grip window (a clean cylinder). For the Meshy tools, the grip-region cross-section is sculpted, with wraps or ornaments outside a primary shaft, so a single diameter is only an estimate: twice the peak of a 5-bin-smoothed radius histogram in the 15–90 mm radius band, over Y ∈ [−0.65, −0.20] m (about 20–55% of length from the pommel). Mid-window 2 cm checks are noted where they disagree. In-game diameter is the model-space figure times the uniform scale Forge ships, once that scale is set. Warden measures the handle surface the palm actually seats on, on that uniformly scaled shipped mesh.

| File | Role | Overall length (model, Y) | Grip-region diameter (model space) |
|---|---|---|---|
| `axe-meshy.glb` | Scoring tool | 1.9031 m | ≈146 mm primary-shaft estimate (2 cm mid-window check 138 mm). Not a clean cylinder; wraps extend farther (p50 diameter ≈272 mm). |
| `pickaxe-meshy.glb` | Pickaxe scoring tool | 1.9028 m | Cross-section is multimodal (window histogram peak ≈178 mm; 2 cm mid-window check ≈54 mm; outer span ≈260 mm). No single precise diameter is published here. |
| `axe-field-grip.glb` | Currently equipped by `weapon_orbit.gd`; not the Meshy source | 1.9031 m | ≈106 mm primary-shaft estimate (2 cm mid-window check 102 mm). Added in `73d79cb5`, not in `dc2c7a2f`. |
| `axe.glb` | T09 tool currently equipped by `character_kit.gd` | 0.7100 m | 142 mm (clean cylinder; p50 142 mm, p95 146 mm). In game at ×1.357: length 0.95 m, diameter ≈193 mm. |
| `pickaxe.glb` | T09 tool currently equipped by `character_kit.gd` | 0.8000 m | 144 mm (clean cylinder; p50 and p95 144 mm). In game at ×1.357: length ≈1.086 m, diameter ≈195 mm. |

Already-committed runtime tool files are not removed by this policy; new or replacement tool sources follow the Meshy originals, this no-thinning rule, and the uniform-scale rule.

### 5. Carry crate — chin-based hold

Canonical handheld crate: `cargo_crate.glb` at isotropic scale **×0.418848**, size **40 × 20.5 × 29.5 cm**, carried two-handed at the chest. Crate size is fixed; only the hold height changes with the character.

- Crate top = measured chin − 0.06 m on each rig.
- **Pass window:** crate top between chin − 0.10 m and chin − 0.03 m.
- No part of the crate covers the mouth or nose in the front and in-game camera views (no face occlusion). Nothing intersects the coat or the hands.
- Survivor and companion chins are **measured on each rig**. Never scale a chin from Coat A or from another mesh.

**Coat A (player, 1.90 m), measured by Loom on 2026-11-30:**

- Chin: **1.565 m** (the earlier 1.68 m figure lands on the nose tip, not the chin).
- Crate top: **1.505 m**.
- Hold center: **1.40 m**.
- Pass window: **1.465–1.535 m**.

A crate top of **1.30 m** on Coat A fails. That placement is a belly carry, 26.5 cm below the measured chin, and outside the pass window.

### 6. Visual target

The visual target for scoring is the reference videos and images in this GitHub repository. Kaleb, 2026-11-30, quoted exactly: **"The reference videos and images are on github to that we should be matching."**

The definitive file list is **frozen** in [REFERENCE_SET_FROZEN_2026-11-30.md](REFERENCE_SET_FROZEN_2026-11-30.md) and [REFERENCE_SET_FROZEN_2026-11-30.json](REFERENCE_SET_FROZEN_2026-11-30.json). Kaleb merges that freeze. Until it is on `main`, reviews that need this list stay blocked on the affected dimensions. Score only the files marked **target**. Files marked **context** or **superseded** are not scoring targets. A MISSING target blocks the dimensions that need it; do not substitute another video or still.

**Character 1 / Coat A.** Canonical target: `Docs/Design/CharacterTurnarounds/2026-11-26/character-1-design-18617/sources/18617-original.jpg`, sha256 `d73c3860d5aca2cdf92a7c337c9a720acdda477c08f5b54dd1695dd7f312447c`. Kaleb: **"Character 1 is the Nov 26 bright blue 18617 look with belt and hip pouch."** 1.90 m adult proportions are the approved adaptation of its chibi silhouette. The Nov 24 navy sheet and the navy/orange-trim C1 stills (`native-reference/Character1/`, `reference-style-01/selected/character-1-*`) are superseded and are not targets. 18617 governs Coat A colour and trim unless Kaleb rules otherwise.

**Characters 2–4.** Face, hair and outfit come from the Nov 27 Meshy fronts:

- `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C2/front.png` (`f5169be8a00dc9a298d46f7497a3d5778ba9fab871217d16cacb1774754296fa`)
- `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C3/front.png` (`f36afabcd187ca4091f3900f0802a12cb1a81cdfc9ec979a62d0cf4575d88b4d`)
- `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C4/front.png` (`c99c4c3e4aeefdae9a96a8967a1c83c629a4a45282b0d834b37b183cc15afab6`)
- lineup: `…/Meshy/Derived-roster-fronts.png` (`942d9c96a1babf240ef50c939ea1c090c829055af138e8609a8178b260f6460b`)

Kaleb: **"Use the Nov 27 Meshy faces and outfits but build characters 2-4 tall"** and **"the tall characters 2-4 is what i want just without the backpacks."** Later the same day: **"Make survivors 2-4 1.90 m, same as Character 1."** Build them at 1.90 m with no backpacks. The Nov 24 sheets are proportion context only.

**Animation / feel.** Locked sequences (on this branch):

- `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/A-fishing-upgrade.mp4` (`82cfe255735a8c4cdc399b217777dddeb2d8e24922c10ca2209a823f4581f79b`)
- `…/B-axe-upgrade.mp4` (`23e9bccc761ec627aa05d0d46849db51c27701842cf8b7ac987255472235af4e`)
- `…/B-camp-purchase.mp4` (`140eedc57630289a93ebb6d18187802ac5c64ec206e2efee15d3f02116ebc760`)

Primary videos A and B (`Screen_Recording_20260817_124839_YouTube.mp4`, sha256 `62f7cfe644de3826cfdd6d91bc23c0ab8d9e4fde3e175c90f762e604547bb0ca`; `Screen_Recording_20260817_124510_YouTube.mp4`, sha256 `4c9051cbea6df0efa3e7288b13b6d17da46e857274869b0b43d2f96ff6cc79d2`) are **MISSING**. They are documented only as hashes. Kaleb must re-upload those exact files. Do not substitute. The T05 stills in `Docs/Production/T05/ReferenceFrames/` remain targets for their listed timestamps only, not for motion.

**Comparison camera.** Use the shipped field game camera from `HavenlineLevel1/field_opening.tscn` on the 0.10.8 branch (`origin/alfred/t10-0108-save-regress-2026-11-30` @ `301f835a`): orthographic, size 13.0 m on the short axis at zoom 1.0, authored offset `Vector3(7, 11, 11)` then `look_at` the actor, Fold7 cover aspect 1080×2520 and inner aspect as in the T04 display list, internal buffer at least 3840×2160. File:line citations are in the freeze document.

**Hand test.** Pre-existing rest-pose pairs must not get deeper. The policy wins over any 0.1 mm allowance. See [HAND_TEST_SPEC.md](HAND_TEST_SPEC.md) §1a.

Copies under `Docs/RepositoryArchive/` and later QA capture videos are not the visual target unless the frozen list names them as targets.

## Evidence that is required to close reference-sensitive work

1. **Exact candidate and inputs.** Record the full candidate commit, policy ID and SHA-256, source manifests, selected images/video moments, editable/runtime asset identities, scene and relevant instances. Keep the raw independent review and its hash.
2. **Complete applicable coverage.** The task packet freezes required dimensions, views, use states and reference-sensitive dimensions in otherwise nonvisual reviews. Critic applicability is the union of the task graph, critic matrix and stronger resource/action/style contracts. C5 is mandatory for T09/T16/T19/T21/T23 and for any new actor or region action that requires motion evidence. Omitting a critic from an older graph cannot waive it.
3. **Actual in-game appearance.** Inspect the normal gameplay camera, meaningful additional angles and close-ups. Compare proportions, silhouette, material/palette, scale, contact and composition with the selected references. A static archive receipt or attractive studio render cannot approve the implemented asset.
4. **Complete behavior.** Motion reviews inspect full cycles and transitions, including feet/toes/knees, grip, weight transfer and clipping. Machines and transport need their relevant idle, running, empty, full, blocked and resumed states. A passing run clip cannot approve an entire character rig.
5. **Evidence appropriate to the claim.** Audio claims require listening; timing and transitions require actual playback; physical-device claims require the specified device evidence. A contact sheet cannot prove unseen motion or sound. Desktop geometry cannot prove physical folding or sustained device performance.
6. **Named differences and their disposition.** Record concrete deviations with reference and candidate locations, responsible owner and repair/retest evidence. Zero known unapproved reference deviations and zero unresolved mandatory defects are required. An upstream visible defect routes to its owner and remains a blocker to the affected approval while independent authorized work continues.
7. **Independent review and integration retest.** A separate reviewer inspects the frozen candidate and full required evidence. Keep rejects unchanged. Repairs invalidate the affected reviews and require fresh evidence and retesting. Existing explicit user signoff requirements remain in force.

The current C5 contact-sheet runner performs interim static screening only. Final C5 approval requires a separate, source-bound independent session that actually plays the full required cycles and transitions. Use the [external independent-review contract](EXTERNAL_INDEPENDENT_REVIEW_TRANSPORT.md). Its stored review must identify the decoded video artifacts and complete reviewed ranges; a static screening result cannot be promoted by changing its label.

The deterministic checks verify identity, declared coverage, score boundaries, evidence custody and dispositions. They cannot themselves judge the artistic correctness of pixels or prove that a reviewer watched a full cycle. The independent visual/motion/audio inspection is still required.

## Concrete rejection examples

Wrong character proportions or scale, including a Coat A / player body at 1.75 m or a hired survivor or companion 2–4 at 1.75 m; thin or incorrectly oriented fence/gate geometry; cooker-side reversal; altered material language; paths painted outside the approved camp; a displaced central furnace; fewer than the required usable bidirectional openings; unreadable mixed carry types; sliding feet; a grip that penetrates the handle, floats off it, or looks unnatural; a transfer without the required custody/accounting; and obscured or off-reference UI cannot be excused by a high overall score. A naturally seated tool grip that does not fully wrap the handle, or a Meshy tool handle left at its authored thickness, is not by itself a defect. A Meshy tool placed with a non-uniform scale — any two of the three scale axes differing by more than 0.1%, including the current `weapon_orbit.gd` `AXE_SCALE` `Vector3(.68, .74, .42)` and `PICK_SCALE` `Vector3(.64, .83, .50)` — fails. A Coat A crate top of 1.30 m, or any crate top outside the chin-based pass window, fails. These examples do not replace the complete task-specific requirements.

An observed mandatory mismatch fails even when the numeric result is 9.9 or 10. A reviewer must report honest uncertainty, low scores and missing evidence. Prompts and schemas must not force a passing number because a defect list is empty. Repeatedly rescoring unchanged work to force a pass is forbidden. A genuinely erroneous review can be corrected through documented evidence-based adjudication; preserve the original finding and explain the correction. No quorum can overrule an unresolved mandatory defect or the owner's explicit rejection.

## Forward enforcement and historical custody

- `reference_acceptance.py` is the shared forward score/binding contract. The critic harness, specialist runner and final closure gate consume it. Final records bind the current policy; stale/missing bindings and interim dispositions cannot approve a task.
- `reference_style_lock.py` detects relevant changes across the declared and discovered current project roots. `shipping_visual_gate.py` checks the source-bound active build project, every selected shipped dependency and explicit final signoff. The current active root is `HavenlineLevel1/`; preserved `HavenlineGodot/` does not automatically ship. A changed or newly selected project root must be declared and bound to build evidence; arbitrary candidate exclusion rules cannot hide shipped content. Source-resolution failures cannot produce an empty-scan approval.
- `validate_migration.py --forward-policy-only` checks the current graph/matrix/policy projections. Its result is policy consistency, not game approval. The migration program's historical receipt checks retain their original recorded scoring rules.
- Historical receipt preservation requires the exact task, candidate, receipt path and pinned SHA-256 bytes. It returns `HISTORICAL_RECEIPT_ONLY` with `approval_allowed: false`. Reusing an old candidate SHA in a new review does not select the historical rule.
- The frozen research package under `ReferenceRefresh/2026-11-27/` remains the evidence of the earlier audit. Its acceptance snapshot is superseded for forward work by the 2026-11-30 standard already on `main`. Reproduce a dated audit at its pinned commit; do not relabel old scores or alter its freeze and critic receipts.

The original task identities, dependencies, lifecycle states, ownership, rejected evidence and invalidation records are preserved. No game-wide match score is assigned by this policy work.

## Diff summary (this wording follow-up vs the merged 2026-11-30 text)

Changed in this wording follow-up:

- Score floors, policy ID, and exact-10 visual gates are unchanged. Historical receipt SHA-256 values are unchanged. `FINAL_VISUAL_SIGNOFF_TEMPLATE.json` is unedited (it already names this policy ID).
- Stretch is named **UV stretch p99 (texture-space distortion), `fist_cf` ≤ rest on the same mesh**. Edge-length ratio is not used.
- Contact-gap mapping: thumb tip pad → nearest of palm, index, or middle; index, middle, ring, and pinky tip pads → nearest of palm or thumb.
- Measurement tools are named: `measure.py` for GLB inventory; `score_hands.py` for intersection, penetration, contact gap, and UV stretch. Both are cited at their current box paths and are not on `main`.
- Scoring tool is `axe-meshy.glb` and pickaxe scoring tool is `pickaxe-meshy.glb`, with sha256, Meshy task IDs, and first-add commit `dc2c7a2f` (every `73d79cb5` first-add claim is corrected). Identified by Loom against Kaleb's Meshy tasks. Current game code still equips `axe-field-grip.glb` / `axe.glb` / `pickaxe.glb` in places; Forge is wiring the Meshy tools.
- Uniform-scale pass/fail: all three scale axes equal to within 0.1%. Current `weapon_orbit.gd` `AXE_SCALE` and `PICK_SCALE` fail and are being replaced by Forge. In-game scale is TBD by Forge wiring.
- Visual target clause: repo reference videos and images, per Kaleb; the definitive list is frozen in REFERENCE_SET_FROZEN_2026-11-30 (C1 18617, C2-C4 Meshy fronts, locked videos, T05 timestamp stills). Primary videos A and B are MISSING. Cited folders are classified as target, context, or superseded. Navy/orange-trim C1 stills are superseded.
- Stale pre-merge language that still treated `havenline-reference-acceptance-2026-11-27` as the authority on `main` is corrected. PR #111 already merged the 2026-11-30 policy.

Historical diff of the merged 2026-11-30 policy versus 2026-11-27 (unchanged as history):

- Policy ID `havenline-reference-acceptance-2026-11-27` was replaced by `havenline-reference-acceptance-2026-11-30` in this standard, in `REFERENCE_ACCEPTANCE_POLICY.json`, and in `FINAL_VISUAL_SIGNOFF_TEMPLATE.json`, and was merged to `main` in PR #111.
- Added the 2026-11-30 decisions / changelog and the five owner-approved adaptations: two-height character standard; `fist_cf` replacing the strict fist; natural-seating tool grips with no full-wrap requirement; Meshy tool models as authored, never thinned or re-thickened; chin-based carry-crate rule from `41e34948`.
- Revision r2: `fist_cf` numeric floors are confirmed by Warden, 2026-11-30 (0 new intersections with listed rest-pose pairs exempt only if they get no deeper; 0 mm new penetration at 0.1 mm resolution; stretch p99 no higher than rest, changeable only by Kaleb if unreachable; maximum contact gap 1.0 mm from each finger pad). Grip machine floors were added the same way (0 mm handle penetration at 0.1 mm resolution; palm and each facing finger pad within 1.0 mm; plus in-game-camera close-ups). The `model_binaries_in_public_repo` key from revision r1 was removed for lack of a Kaleb quote. Kaleb resolved the tool-model question on 2026-11-30: "My Meshy tools exactly as I made them." Loom's `axe-thin-grip.glb` is not to be used.
- Rejection examples spell out the height, grip, handle-thickness and crate-top failures those rulings create, and they no longer treat a non-wrapping but naturally seated grip as "incorrect grip" by itself.

Unchanged:

- All score floors and exact-10 visual gates (reference-sensitive final dimensions >= 9.9; C1–C5 and C11 exact 10.0 under the whole-frame and shipping policies; other mandatory specialist dimensions >= 9.5; 9.5 is interim only).
- No averaging or upward rounding; unrounded per-dimension scores; missing evidence is BLOCKED.
- Evidence requirements, independent review, C5 full-cycle rule, historical receipt pins, task identities, and enforcement boundaries.
- Historical receipt SHA-256 values in the policy JSON, and every other policy field not named above.

Dated 2026-11-27 freeze and binding snapshots that still pin the 2026-11-27 policy SHA-256 are left unedited.

- Visual reference freeze (this revision, after PR #115): the file list is frozen; C1 is 18617 at 1.90 m; C2-C4 are the Nov 27 Meshy fronts at 1.90 m (same as Character 1) with no backpacks; locked sequence videos are in-repo; primary A and B are recorded as MISSING; HAND_TEST_SPEC §1a drops the 0.1 mm rest-pose depth allowance. Score floors are unchanged. Kaleb later the same day: "Make survivors 2-4 1.90 m, same as Character 1", replacing the earlier 1.75 m survivor height.

## Use on the current candidate

From a checkout containing this policy and the current production tools:

```sh
python3 tools/havenline/production/validate_migration.py --forward-policy-only
python3 -m unittest discover -s tools/havenline/production/tests -p 'test_reference_acceptance.py'
```

Generate a current binding with `reference_acceptance.acceptance_binding()` when preparing a new review packet. Each required raw critic record carries that binding, exact source identity, the full required score map, explicit coverage and defect disposition. Validate each record through `critic_harness.py validate-raw`; use the complete final closure and visual signoff checks for approval. A standalone score check is insufficient.

The source and media gates require Python 3.11+, Git, Pillow, FFmpeg and ffprobe. Missing source objects or media tooling block the relevant check; they do not produce a pass. Historical T03 quorum/supplement and T10 transport/export outputs are explicitly non-approving diagnostics. T12 record/bundle consistency checks also remain pre-disposition checks and do not replace current full closure.

The main-branch tools are available for candidate review. Active development branches must incorporate and run them on the actual candidate before claiming the new standard. This update does not activate archived workflows, alter branch protection, merge gameplay branches or manufacture owner approvals. Those deployment boundaries must remain explicit in any delivery report.

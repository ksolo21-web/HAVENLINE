# Havenline Character 1 — independent review of the adapted copy

## Decision

**PASS — motion 9.9/10; exact character/design preservation 10/10.**

The reviewed export passes all **326 review rows**: the 322 required part, clip and global rows, plus four specifically tested offline transition conditions. The review covers **39 parts, all 64 skin joints, and both supplied clips**. The skill's release checker returned PASS with no missing evidence or coverage errors. The stricter project motion threshold of 9.9 is met.

This is an independently reviewed **adaptation of the existing fitted 64-joint rig**, using actual Meshy motion in three upper-limb rotation tracks. It is not an approval of the fresh 28-joint Meshy automatic rig, which was rejected. The original character remains untouched.

| Identity | Value |
|---|---|
| Export | `meshy_output/havenline-character-copy/adapted_candidate_v4/Havenline-Character1-Img2-Adapted-Copy-v4.glb` |
| Exact SHA-256 | `0a164a31f353e4b249e9084e27100fb76e200b3a81396c9dd4c01f4c864d6f75` |
| Source SHA-256 | `639be377fe8d492370ff1e636ede6003f72b412addcdd769776f20c485b3b5e4` |
| Skeleton | Original fitted 64-joint hierarchy, including all 14 garment controls |
| Geometry | Original 17,981 GLB vertices and 25,333 triangles |
| Clips | Walk: 0.933333337 s; Run: 0.733333349 s |
| Playback | In place; no traveling root-motion or engine locomotion approval |
| Reviewer | `/root/rig_critic`, separate from the candidate builder |

In each clip, 177 of 180 source channels remain byte-identical. The changed channels are the rotations of `Forearm.L`, `Hand.L` and `Hand.R`, using a 25% Meshy contribution. The source shoulders, upper arms, right forearm, lower-body motion, root, scales and garment correction tracks remain intact. Original geometry, indices, normals, UVs, skin weights, inverse binds, node graph, materials and image bytes are preserved.

## Evidence actually reviewed

The critic generated and inspected actual textured model renders. No generated or imagined imagery was used as review evidence.

- Twenty complete cycle sequences: front, back, both sides, front three-quarter, rear three-quarter and four lower-body close views for each clip. Walk has 29 rendered frames per view; Run has 23.
- Six meaningful PBR rest angles, with additional boot closeups.
- Ground-referenced front, rear and side lower-limb views; anatomical hip/knee/ankle/toe overlays alongside the unoverlaid textured surfaces.
- Low-angle garment/sole/hem views, plus the actual end/start loop neighborhood.
- Eight sets of neighboring subframes around each limb's largest internal angular-velocity change, backed by 240 Hz transforms.
- Front/side closeups of both elbows and both knees at their true maximum bends, located by a 240 Hz scan.
- Six explicit source-contact witnesses, traced to actual face IDs and inspected with material context.
- All sixteen corrected transition sequences: 25 rendered poses per view, four views per condition, for four conditions.

The images were inspected sequentially through full cycles and transitions. Motion MP4s are also supplied. The reviewer does not claim a continuous-video sensory playback capability that was unavailable in this environment.

Walk and the static PBR captures were generated from v3, then proven to be exact v4 equivalents. This is evidence reuse with a current-file proof, not reuse of an old score: all 180 Walk channels match, and all skinned positions and normals are array-identical over 114 sampled Walk poses. Static geometry, materials, images, nodes, skins and binds are identical. Run, transition and supplemental v4 motion evidence was generated from the exact final file.

## Motion, feet and deformation

Both clips read as compact stylized locomotion. The body balance, opposed arm and leg action, head and glasses attachment, collar, belt, pouch and boot controls remain coherent. No new silhouette collapse, limb flip, unstable attachment, cuff detachment or severe boot fold remains.

Both knees retain stable tracking. Front and rear motion views and the numerical alignment checks show no inward knee collapse, ankle convergence or leg crossing. The closest opposite-boot material vertices remain separated; this distance is used as a diagnostic alongside the actual full-surface collision scan, not as a substitute for it.

| Contact/loop measurement | Walk | Run |
|---|---:|---:|
| Minimum physical surface height | +1.497 mm | +2.980 mm |
| Maximum loop endpoint surface residual | 0.195 mm | 1.672 mm |
| Maximum seam velocity change, sampled at 240 Hz | 0.460 m/s | 0.902 m/s |
| Largest internal adjacent velocity change at the same rate | 0.707 m/s | 1.097 m/s |

The contact judgment uses the actual complete stride, heel/toe roll and swing clearance, not only the positive minimum height. Support is close to the floor, with deliberate swing/airborne phases. The physical boot soles retain their shape. Surface-based forefoot measurements show about 1.0–1.5 degrees of relative flex across the stride, in addition to ankle/heel roll. This is consistent with the character's stiff winter soles; it is not presented as a pronounced soft-shoe bend. Original toe controls have actual weighted vertices, so the finding does not rely on an unweighted toe bone.

The clips are in place. Backward motion of the stance foot is therefore expected. The review does not certify world-speed matching, runtime foot locking or absence of skating in a game controller that has not been integrated.

### Why the motion score is 9.9 rather than 10

The source garment animation retains a small endpoint mismatch, concentrated at vertex 13797, predominantly driven by `BootTrouserHem.R`. It measures 0.195 mm in Walk and 1.672 mm in Run. There is no visible pop in the rendered seam neighborhood, and the measured seam velocity changes are below the largest adjacent changes inside the same clips. The loop is visually smooth for this scope, but is not mathematically identical at its endpoints or continuously differentiable everywhere.

That inherited residual is a specific minor polish item. The protected source lower-body and garment tracks were retained instead of changing approved motion simply to claim a perfect score.

## Surface clearance and preserved layers

An independent quantitative scan covered all **2,992 potentially changed triangles against the entire 25,333-triangle character** at **204 poses**: 114 Walk and 90 Run samples at 120 Hz. The broadphase conservatively includes coplanar proposals; the narrowphase tests both edge directions and coplanar area overlap. Shared-boundary-only cases are classified separately.

The final candidate has **zero crossing, contact or area-overlap events within the changed-surface scope** at those poses. There are zero introduced pairs, zero enlarged shared events and zero unclassified degenerate pairs. Every omitted vertex is exactly equal to the same-time source position, so all other source contacts retain identical geometry and extent at those samples.

The source is not a globally disjoint mesh. It contains authored layered/folded surfaces in the fur cuffs, coat and head seams, plus a tiny original sleeve/coat graze. Those were not silently treated as an automatic pass. The critic inspected the reported witnesses in actual textured views:

| Witness | Visual disposition |
|---|---|
| Rest, faces 1827/18164 | Layered right boot-fur ring remains attached and coherent. |
| Walk 0.583333 s, faces 1168/1171 | Small original left-fur seam facets remain; no new widening tear or detached patch through the cycle. |
| Run 0.633333 s, faces 1833/18167 | Right fur cuff, strap attachment and boot volume remain intact. |
| Rest, faces 23151/23383 | Invariant original coat construction; exterior trim, belt, buckle and pouch remain coherent. |
| Rest, faces 10603/10607 | Original head/ear/eyewear seam; no new visible intrusion or detachment. |
| Walk 0.583333 s, faces 11459/24042 | Original imperceptible cuff/coat graze retained; it is not described as positive geometric clearance. |

The numeric witness lengths are intersection-segment lengths, not penetration depths. This review approves the preserved authored layered construction within the exact-character-copy scope. It does not assert zero geometric intersections everywhere or provide a continuous-time swept-collision proof.

## Four explicit offline transitions

The generic 0.20 s local-TRS crossfade was tested first and **failed grounded-contact review**. Its minimum floor heights ranged from −2.478 to −4.209 mm. The lower surface was exactly the same on the source and candidate, so this was an existing mixer behavior rather than an introduced rig defect. The failed diagnostic and its metrics remain preserved.

The corrected review mixer applies a uniform vertical lift after the same local-TRS blend. It targets 0.1 mm minimum clearance and uses a 0.25 mm smoothing band. It leaves normals, X/Z coordinates, relative geometry and both GLB files unchanged. The correction is identical on source and candidate and is zero at all eight clear transition endpoints.

| Explicit condition | Duration | Initial common phase | Result |
|---|---:|---:|---|
| Walk → Run | 0.20 s | 0.0 | PASS under the grounded review mixer |
| Walk → Run | 0.20 s | 0.5 | PASS under the grounded review mixer |
| Run → Walk | 0.20 s | 0.0 | PASS under the grounded review mixer |
| Run → Walk | 0.20 s | 0.5 | PASS under the grounded review mixer |

All 100 corrected transition poses were independently recalculated for both source and candidate. The minimum is 0.1 mm within floating-point roundoff, with a maximum lift of 4.309 mm. The original mixer, raw poses, normals, protected file hashes and the correction formula were independently verified. The lift is continuously differentiable as a function of the raw minimum height; a continuously differentiable time trajectory is not claimed when the identity of the lowest vertex changes.

The actual corrected renders show no new pop, body/stance distortion or visible clipping. A further 100-pose changed-surface/full-character scan found zero candidate crossing/contact/area events and exact source equality outside the affected surface scope.

**These are offline review transitions, not extra baked GLB clips.** The copy still contains only Walk and Run. No Godot controller, traveling locomotion, arbitrary phase pair, different transition duration or engine-specific blend implementation is approved.

## Export and capability boundaries

The exact final file was reopened with the independent evaluator and imported successfully into Blender 4.3.2. Blender recovered the 64-bone armature and both actions. Blender's importer internally merges some coincident vertices; the GLB's source topology and vertex data remain unchanged.

The model has mitten geometry with original finger chains. The review covers every existing joint, including zero-direct-weight descendants, but makes no claim of separately modeled fingers or finger gestures. No facial-expression or lip-sync capability is claimed. The untouched source retains its original Idle and FieldRun clips; they are not included or newly approved in this two-clip copy.

## Review records

- `adapted-v4-whole-rig-ledger.json`: all 326 individual decisions, exact file identity, evidence paths and limitations.
- `adapted-v4-release-gate.json`: the hard coverage/hash/evidence gate, plus the strict 9.9 project-threshold result.
- `adapted-v4-review-evidence-manifest.json`: 120 referenced evidence and playback files, with hashes and sizes for durable handoff.
- `adapted-v4-baseline-visual-disposition.json`: six explicit preserved-contact judgments.
- `adapted-v4-evidence-equivalence.json`: exact proof for reused Walk/static captures.
- `adapted-v4-blender-import.json`: exact-current-file importer result.

The rejected fresh Meshy output, failed retarget trials and rejected v1–v3 adaptations remain rejection history. Their earlier failures were not relabeled as passes. This decision applies only to the exact v4 bytes and the scope above.

## Part-by-clip coverage

Each PASS below consists of separate transforms, deformation, clearance and temporal decisions for that part and clip. The JSON ledger contains the associated evidence for every row.

| Part | Walk | Run | Mapped joints |
|---|---|---|---|
| root | PASS | PASS | Root |
| pelvis | PASS | PASS | Pelvis |
| spine | PASS | PASS | Spine |
| chest | PASS | PASS | Chest |
| neck | PASS | PASS | Neck |
| head_face | PASS | PASS | Head |
| hair | PASS | PASS | Head |
| eyewear | PASS | PASS | Head |
| hood_collar | PASS | PASS | Chest, Neck, Head |
| torso_coat | PASS | PASS | Pelvis, Spine, Chest |
| coat_hem | PASS | PASS | Pelvis, BootFitPelvis.L, BootFitPelvis.R |
| belt_buckle | PASS | PASS | Pelvis |
| pouch | PASS | PASS | Pelvis |
| shoulder_L | PASS | PASS | Clavicle.L, UpperArm.L |
| upper_arm_elbow_L | PASS | PASS | UpperArm.L, Forearm.L |
| forearm_cuff_L | PASS | PASS | Forearm.L, Hand.L |
| hand_L | PASS | PASS | Hand.L |
| digits_L | PASS | PASS | Index1.L, Index2.L, Index3.L, Middle1.L, Middle2.L, Middle3.L, Ring1.L, Ring2.L, Ring3.L, Little1.L, Little2.L, Little3.L, Thumb1.L, Thumb2.L |
| hip_thigh_L | PASS | PASS | Thigh.L, BootFitThigh.L |
| knee_calf_L | PASS | PASS | Shin.L, BootFitShin.L |
| ankle_heel_sole_L | PASS | PASS | Foot.L |
| forefoot_toe_L | PASS | PASS | Toe.L |
| boot_fleece_L | PASS | PASS | BootFleece.L |
| trouser_hem_L | PASS | PASS | BootTrouserHem.L |
| boot_upper_fastener_L | PASS | PASS | BootUpperFastener.L |
| boot_lower_fastener_L | PASS | PASS | BootLowerFastener.L |
| shoulder_R | PASS | PASS | Clavicle.R, UpperArm.R |
| upper_arm_elbow_R | PASS | PASS | UpperArm.R, Forearm.R |
| forearm_cuff_R | PASS | PASS | Forearm.R, Hand.R |
| hand_R | PASS | PASS | Hand.R |
| digits_R | PASS | PASS | Index1.R, Index2.R, Index3.R, Middle1.R, Middle2.R, Middle3.R, Ring1.R, Ring2.R, Ring3.R, Little1.R, Little2.R, Little3.R, Thumb1.R, Thumb2.R |
| hip_thigh_R | PASS | PASS | Thigh.R, BootFitThigh.R |
| knee_calf_R | PASS | PASS | Shin.R, BootFitShin.R |
| ankle_heel_sole_R | PASS | PASS | Foot.R |
| forefoot_toe_R | PASS | PASS | Toe.R |
| boot_fleece_R | PASS | PASS | BootFleece.R |
| trouser_hem_R | PASS | PASS | BootTrouserHem.R |
| boot_upper_fastener_R | PASS | PASS | BootUpperFastener.R |
| boot_lower_fastener_R | PASS | PASS | BootLowerFastener.R |

# Havenline Meshy / img2threejs rig experiment

This checkpoint records executable tools, exact input/output identities, and rejected trials. **The character experiment is not approved.** The raw Meshy motion, the restored 28-joint copy, the cuff-only trial, the full-body retarget, and adapted version 1 were rejected. Version 2 was superseded after worse existing right-cuff contact in Walk. Version 3's Walk comparison passed, but its Run developed local right-elbow sleeve folds in a denser scan. Adapted version 4 is awaiting independent review. A successful code checkpoint or geometry comparison is not a character-quality pass.

## Provenance and scope

- Requested post: <https://x.com/NickDevFE/status/2095497040205631919?a=M1GsKgTQz83UX2oUy9I&s=19>. Canonical post: <https://x.com/NickDevFE/status/2095497040205631919>.
- The indexed [post mirror](https://twiscan.com/en/x/NickDevFE/2095497040205631919) identified the img2threejs v1.5.2 character pipeline. Direct X retrieval was unavailable. The [upstream pipeline description](https://github.com/img2threejs/img2threejs/blob/main/docs/pipelines/character-rigging-animation-1.5.2.md) describes image generation, rigging, animation, VFX and Three.js. This experiment starts from an existing character and uses Meshy for the new rig/motion donor; image generation and the VFX/runtime stages are outside its scope.
- Selected source: `ksolo21-web/HAVENLINE`, branch `trial/world-one-expansion-2026-11-26`, commit `fad3af0a45e94262737077ae513827b5042adb41`, asset `HavenlineLevel1/assets/characters/Character1Fresh.glb`. Local name: `source_assets/repo_Character1Fresh.glb`; SHA-256 `639be377fe8d492370ff1e636ede6003f72b412addcdd769776f20c485b3b5e4`.
- Source inventory: 17,981 vertices, 25,333 triangles, 64 joints, three embedded PNGs, and original Idle / Run / Walk / FieldRun clips. The source and active game asset remain the comparators; experiment files are separate copies.
- One Meshy rigging job succeeded and cost **5 credits**. Its input preserved the source surface while removing the old rig. The job used a Mixamo-style skeleton, 1.75 m height and no finger rig for the mitten-shaped hands. The commands below replay downloaded results and make no paid service requests.

Pinned Apache-2.0 upstream sources are installed locally by `bootstrap_img2.py`:

| Dependency | Repository | Commit |
|---|---|---|
| Character tools | [img2threejs/plugin-character](https://github.com/img2threejs/plugin-character) | `796dd9caf3f299958cf75b2294f54b37dc23ada9` |
| Core harness | [img2threejs/img2](https://github.com/img2threejs/img2) | `76c6fd99912e4964c6df55dcfa25305eeb3db020` |

## What actually ran

1. Freeze the selected GLB with upstream `rig_glb_reference` and `rig_mesh_parity`. Add exact packed-accessor, texture, material and rest-transform fingerprints with `img2_adapter.py`.
2. Submit a separate unrigged copy to Meshy; retain the returned rig and Walk/Run donor GLBs. Raw output changed vertex bookkeeping and material metadata, and failed motion review.
3. Restore the original surface bytes with `preserving_meshy_rig.py`. Ordered triangle corners establish the donor mapping, including eight seam splits and sixteen retained unused source vertices. A static skeleton alignment and adjusted inverse bind matrices reconcile Meshy's small recentering. This restores geometry; it does not repair poor motion.
4. Sample clips with genuine upstream interpolation at at least 120 Hz. Measure actual skinned vertices, seams and cuff strain. A bounded cuff-weight trial was tested and rejected because it opened seams. The original 64-joint garment controls were then retained for a separate retarget trial, which was also rejected.
5. Adapt a bounded subset of Meshy rotations onto the original calibrated clips. Version 1 used a 25% donor blend on eight shoulder/arm/hand rotation tracks and preserved the other 172 of 180 tracks per clip. Independent collision review rejected it. Version 2 preserves the shoulders and upper arms and changes only four forearm/hand rotation tracks; it resolved three introduced region collisions but worsened existing right-cuff contact in Walk. Version 3 restores the original Walk right-forearm rotation and passed its Walk comparison. A denser Run scan then found eight new right-elbow sleeve-fold pairs, involving forearm/upper-arm weights and no hand influence. Version 4 preserves the original right forearm in both clips; its builder reports 177 unchanged channels out of 180 in each clip. Version 4 is still under review.

| Artifact | SHA-256 prefix | Recorded outcome |
|---|---|---|
| Raw Meshy rig | `7ea57d8b4cc8` | Rejected: strict geometry/material parity and motion |
| Original-surface 28-joint copy | `fef7bd5849bf` | Preservation passed; motion rejected |
| Cuff-only weight trial | `a23d54994e6d` | Rejected: new seam/boundary distortion |
| Original 64-joint full-body retarget | `310fa5e4d803` | Rejected: floor penetration and cuff deformation |
| Adapted v1, eight rotation tracks | `3cda6c8a2a8d` | Preservation passed; arm/coat collision rejected |
| Adapted v2, four rotation tracks | `6b670afe1ce6` | Superseded: worse existing Walk right-cuff contact |
| Adapted v3, three Walk / four Run tracks | `a71a6e56cb86` | Walk comparison passed; superseded after Run right-elbow folds |
| Adapted v4, three tracks per clip | `0a164a31f353` | Pending independent motion/collision review |

Full paths and hashes are in `evidence/public_experiment_manifest.json`. Version 1's same-time scan proved zero change for all 4,245 vertices below rest-height 0.55 m, with source-equivalent floor, cuff and maximum seam measurements. That numerical result did not prevent an upper-body collision failure.

## Replay and verification

Run from the experiment root, in a separate checkout with the required data archive restored to its manifest paths. Recorded environment: Python 3.12.14, NumPy 2.3.5, SciPy 1.17.0 and Pillow 13.0.0. The builders and numerical scanners use project-local Python dependencies and the pinned img2 checkout. Blender is used by the separate render/collision review. Restoring existing assets and replaying the pipeline requires no new Meshy job.

```sh
python pipeline_tools/bootstrap_img2.py
export IMG2_HOME="$PWD/img2-runtime"

python pipeline_tools/img2_adapter.py freeze \
  source_assets/repo_Character1Fresh.glb --out evidence/replay/source

python pipeline_tools/preserving_meshy_rig.py \
  --source source_assets/repo_Character1Fresh.glb \
  --rig meshy_output/havenline-character-copy/raw_meshy/rigged_character.glb \
  --walk meshy_output/havenline-character-copy/raw_meshy/walking_glb.glb \
  --run meshy_output/havenline-character-copy/raw_meshy/running_glb.glb \
  --output evidence/replay/Havenline-Character1-Meshy-Img2-Copy.glb

python pipeline_tools/img2_adapter.py compare \
  evidence/replay/Havenline-Character1-Meshy-Img2-Copy.glb \
  --source-evidence evidence/replay/source --out evidence/replay/restored-parity

python pipeline_tools/validate_img2_adapter.py \
  source_assets/repo_Character1Fresh.glb evidence/replay/source \
  --out evidence/replay/adapter-validation.json
```

The adaptation builders currently use fixed experiment paths. Run these only in a replay checkout: they read the original source and raw Meshy donor clips at their manifest paths and write their trial output paths. The original source is never their output.

```sh
python pipeline_tools/retarget_meshy_motion.py
python pipeline_tools/adapt_meshy_motion_to_source.py
python pipeline_tools/adapt_meshy_motion_to_source.py --preserve-shoulders
python pipeline_tools/adapt_meshy_motion_to_source.py \
  --preserve-shoulders --preserve-walk-right-forearm
python pipeline_tools/adapt_meshy_motion_to_source.py \
  --preserve-shoulders --preserve-right-forearm
```

**Local helper:** both builders import `GLB` from `pipeline_tools/deps/render_glb.py`. It is a byte-exact copy of the installed `character-rigging-critic` support script; `pipeline_tools/deps/PROVENANCE.json` records the original path, hash and copy scope. No installed skill was modified. Only the GLB reader and pose evaluator are used; the helper's rendering functions still require their separate raster-library setup.

The copy was compared against the original helper on the source's four clips and v3's two clips at at least 120 Hz, plus both rest poses: 621 poses total, with exactly equal joint matrices, vertex positions and normals. See `evidence/portable_dependency_pose_identity.json`. `verify_helper_pose_identity.py` can repeat that check if the original helper is available; normal replay does not need the installed skill.

An isolated replay in a fresh directory copied only the retarget/adaptation builders and their local dependency, linked the original inputs for reading, and ran the retarget followed by `--preserve-shoulders --preserve-walk-right-forearm`. Both complete GLB hashes matched the frozen exports: retarget `310fa5e4d80312d48f208baaeb272408636684c26d11dd9f73e6836b165041d5` and v3 `a71a6e56cb86905a9579c4e96b6d32ccaddc0a78497f391b62b637d250cbed95`. All original input and frozen output hashes were unchanged. Commands, logs and comparisons are recorded in `evidence/replay_byte_identity.json`. This establishes reproducibility of the exported files; character-quality approval remains pending.

The revised v4 builder was then copied into the same isolated tree and run with `--preserve-shoulders --preserve-right-forearm`, reusing the verified retarget without rebuilding it. Its complete output hash also matched the frozen v4 export: `0a164a31f353e4b249e9084e27100fb76e200b3a81396c9dd4c01f4c864d6f75`. That successful stage is appended to the replay evidence, including the revised builder hash and unchanged-original checks.

With the surface scanners present alongside `img2_adapter.py` and `cuff_weight_trial.py`, verify the frozen v4 copy without changing it:

```sh
candidate=meshy_output/havenline-character-copy/adapted_candidate_v4/Havenline-Character1-Img2-Adapted-Copy-v4.glb
python pipeline_tools/img2_adapter.py compare "$candidate" \
  --source-evidence evidence/replay/source --out evidence/replay/v4-preservation
python pipeline_tools/img2_adapter.py measure "$candidate" \
  --landmarks evidence/img2_source/landmarks.json --rate 120 \
  --out evidence/replay/v4-sampling
python pipeline_tools/skin_surface_scan.py "$candidate" \
  source_assets/repo_Character1Fresh.glb --out evidence/replay/v4-surface.json
python pipeline_tools/source_motion_comparison.py "$candidate" \
  source_assets/repo_Character1Fresh.glb --out evidence/replay/v4-source-motion.json
```

The two surface scanners are included in `pipeline_tools`. Earlier measurements staged under the task-specific temporary evidence directory still need inclusion in the evidence archive; their staging paths and hashes are in the manifest. The original source comparator retains its four clips; experimental adapted candidates contain only Walk and Run. The separate full-surface collision scripts retain workspace-specific paths, documented in the manifest, and were left unchanged during active review.

The collision-review checkpoint also includes `conservative_aabb.py` and its C++ source, `verify_collision_revision.py`, and `verify_v4_collision_revision.py`. These belong to the environment-specific review workflow: they use the existing collision scanner and prior evidence paths. The conservative AABB helper additionally requires `g++` with C++17 support and builds its shared library in the temporary directory. Their fingerprints are recorded; their inclusion does not turn a pending scan into a passing result.

## Limits and current blockers

- `rig_glb_reference` extracts an existing GLB skeleton; it is not a general-purpose autorigger. Meshy supplied the new automatic rig. The adapted candidates preserve the original fitted 64-joint rig, so they must not be described as successful fresh autorigs.
- Exact geometry preservation, reorder equivalence and visual quality are separate findings. A tolerant corner match establishes a skin-transfer correspondence; only restored original buffers can establish exact original-buffer preservation.
- Upstream landmark sampling covers six declared joints. The additional scanner evaluates all vertices, but it does not itself certify self-intersection, stance/sliding, transitions or rendered appearance. `anim_action_design` outputs landmark trajectories, not finished joint-animated GLBs.
- Four of the upstream gate's twelve inputs lack producers in the pinned implementation. Its aggregate `blocking: false` setting does not satisfy this project's approval standard. Missing evidence stays untested.
- **Current character blocker:** v4 must complete independent full-cycle collision and multi-angle motion review, including the right elbow, arm/coat clearance, feet, knees, cuffs and transitions. It has no final passing score. All mandatory checks must pass, the project's motion score must be **at least 9.9/10**, and every required quality dimension must also satisfy the user's **strictly above 9.0/10** gate. Neither threshold is lowered by a preservation pass.
- **Checkpoint requirements:** include the manifest-listed data and evidence archive with this code. With the installed Python dependencies and pinned img2 checkout, the builders and numerical verification are replayable without an installed skill. The active collision-review scripts still need their documented workspace setup. Retain rejected attempts and their evidence; do not replace the active game character based on this checkpoint.

This record contains public provenance and local artifact identities only. Service credentials, signed download URLs and private receipts are excluded.

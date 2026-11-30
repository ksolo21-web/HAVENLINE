# Havenline Meshy / img2threejs rig experiment

**The frozen standalone v4 copy passed independent review: motion 9.9/10, design preservation 10/10, and 326/326 mandatory checks passed.** Approval covers its two supplied in-place loops and the four specifically tested grounded offline review transitions. It does not approve an engine integration, replacement of the active character, additional clips or the original fresh autorig. The final decision is recorded in `critic_evidence/adapted-v4-whole-rig-ledger.json` and `critic_evidence/Character1-V4-Independent-Review.md`.

This checkpoint also retains the rejected trials. The raw Meshy motion, restored 28-joint copy, cuff-only trial, full-body retarget and adapted version 1 were rejected. Version 2 was superseded after worse existing right-cuff contact in Walk. Version 3's Walk comparison passed, but its Run developed local right-elbow sleeve folds in a denser scan. A successful code checkpoint or geometry comparison alone was never treated as a character-quality pass.

## Provenance and scope

- Requested post: <https://x.com/NickDevFE/status/2095497040205631919?a=M1GsKgTQz83UX2oUy9I&s=19>. Canonical post: <https://x.com/NickDevFE/status/2095497040205631919>.
- The indexed [post mirror](https://twiscan.com/en/x/NickDevFE/2095497040205631919) identified the img2threejs v1.5.2 character pipeline. Direct X retrieval was unavailable. The [upstream pipeline description](https://github.com/img2threejs/img2threejs/blob/main/docs/pipelines/character-rigging-animation-1.5.2.md) describes image generation, rigging, animation, VFX and Three.js. This experiment starts from an existing character and uses Meshy for the new rig/motion donor; image generation and the VFX/runtime stages are outside its scope.
- Selected source: `ksolo21-web/HAVENLINE`, branch `trial/world-one-expansion-2026-11-26`, commit `fad3af0a45e94262737077ae513827b5042adb41`, asset `HavenlineLevel1/assets/characters/Character1Fresh.glb`. Local name: `source_assets/repo_Character1Fresh.glb`; SHA-256 `639be377fe8d492370ff1e636ede6003f72b412addcdd769776f20c485b3b5e4`.
- Source inventory: 17,981 vertices, 25,333 triangles, 64 joints, three embedded PNGs, and original Idle / Run / Walk / FieldRun clips. The source and active game asset remain the comparators; experiment files are separate copies.
- One Meshy rigging job succeeded and cost **5 credits**. Its input preserved the source surface while removing the old rig. The job used a Mixamo-style skeleton, 1.75 m height and no finger rig for the mitten-shaped hands. The commands below replay downloaded results and make no paid service requests.

Optional tooling maintenance for future work: this run used Meshy CLI **0.8.5**, and the earlier package-version check found **0.8.8** available. Consider updating the CLI before the next Meshy task. No CLI version change or additional paid run was performed here; this maintenance note is separate from the character-quality verdict.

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
5. Adapt a bounded subset of Meshy rotations onto the original calibrated clips. Version 1 used a 25% donor blend on eight shoulder/arm/hand rotation tracks and preserved the other 172 of 180 tracks per clip. Independent collision review rejected it. Version 2 preserves the shoulders and upper arms and changes only four forearm/hand rotation tracks; it resolved three introduced region collisions but worsened existing right-cuff contact in Walk. Version 3 restores the original Walk right-forearm rotation and passed its Walk comparison. A denser Run scan then found eight new right-elbow sleeve-fold pairs, involving forearm/upper-arm weights and no hand influence. Version 4 preserves the original right forearm in both clips, retaining 177 original channels out of 180 in each clip, and passed the final scoped independent review.
6. Test four offline Walk/Run blends at 120 Hz. The unchanged local-TRS mixer needed a uniform vertical correction for floor contact. The grounded review mixer applies the documented smooth positive-part lift after mixing, preserving normals and relative geometry. Independent checks passed all 100 poses per model, including raw-mixer equivalence, identical source/candidate lifts, zero endpoint lift and a 0.1 mm floor within floating-point roundoff. The maximum lift was 4.3085 mm. Collision and rendered transition review passed separately. These are offline review transitions, not baked GLB clips or Godot integration.

| Artifact | SHA-256 prefix | Recorded outcome |
|---|---|---|
| Raw Meshy rig | `7ea57d8b4cc8` | Rejected: strict geometry/material parity and motion |
| Original-surface 28-joint copy | `fef7bd5849bf` | Preservation passed; motion rejected |
| Cuff-only weight trial | `a23d54994e6d` | Rejected: new seam/boundary distortion |
| Original 64-joint full-body retarget | `310fa5e4d803` | Rejected: floor penetration and cuff deformation |
| Adapted v1, eight rotation tracks | `3cda6c8a2a8d` | Preservation passed; arm/coat collision rejected |
| Adapted v2, four rotation tracks | `6b670afe1ce6` | Superseded: worse existing Walk right-cuff contact |
| Adapted v3, three Walk / four Run tracks | `a71a6e56cb86` | Walk comparison passed; superseded after Run right-elbow folds |
| Adapted v4, three tracks per clip | `0a164a31f353` | Scoped independent PASS: motion 9.9, design 10, all 326 checks |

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

The exact executed release-gate helper is also retained as `pipeline_tools/deps/release_gate.py`, with its source and hash appended to the same provenance record. These support scripts remain in the code checkpoint rather than the data ZIP.

The copy was compared against the original helper on the source's four clips and v3's two clips at at least 120 Hz, plus both rest poses: 621 poses total, with exactly equal joint matrices, vertex positions and normals. See `evidence/portable_dependency_pose_identity.json`. `verify_helper_pose_identity.py` can repeat that check if the original helper is available; normal replay does not need the installed skill.

An isolated replay in a fresh directory copied only the retarget/adaptation builders and their local dependency, linked the original inputs for reading, and ran the retarget followed by `--preserve-shoulders --preserve-walk-right-forearm`. Both complete GLB hashes matched the frozen exports: retarget `310fa5e4d80312d48f208baaeb272408636684c26d11dd9f73e6836b165041d5` and v3 `a71a6e56cb86905a9579c4e96b6d32ccaddc0a78497f391b62b637d250cbed95`. All original input and frozen output hashes were unchanged. Commands, logs and comparisons are recorded in `evidence/replay_byte_identity.json`. This establishes reproducibility of the exported files; the separate final critic ledger supplies the scoped quality approval.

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

## Data and evidence delivery

Code stays in the recorded Git checkpoint. After updating `evidence/git-checkpoint.json` to the final code commit, create the data/evidence archive with:

```sh
python pipeline_tools/package_rig_delivery.py --help
python pipeline_tools/package_rig_delivery.py \
  --review critic_evidence/adapted-v4-whole-rig-ledger.json \
  --out /tmp/havenline-rig-delivery/Havenline-Character1-Rig-Evidence.zip
```

The archive contains the delivery GLBs, review video, preview, review records, exact raw Meshy outputs and selected numerical/visual evidence. It omits the original source GLB and records its immutable Git identity. Its index records the exact code checkpoint, selected review status, SHA-256 and size for every payload. Archive creation verifies every ZIP CRC and writes a whole-archive SHA-256 sidecar. Code, compiled libraries, private/session/credential files, signed-URL receipts, replay workspaces and numeric full-frame PNG sequences are excluded. All complete-cycle videos, named contact sheets, witness PNGs, numerical reports and required data files remain included. Only optional generated pose NPZ archives absent from the final critic's evidence manifest are omitted to bound the handoff size; their hashes and sizes are recorded as reproducible intermediates, and the local arrays remain untouched. The interrupted historical `full_surface/full-events.jsonl.gz` stream is also omitted and listed explicitly. The final review's 112 data references are required, with its eight code/compiled references recorded separately as provenance.

The bounded selection omits 12 optional pose-array archives totaling 256,145,521 bytes. Its dry run selects approximately 333.7 MB before ZIP compression, while retaining all required review data and all complete-cycle videos, contact sheets, named witnesses, numerical reports and raw Meshy outputs.

## Limits and handoff status

- `rig_glb_reference` extracts an existing GLB skeleton; it is not a general-purpose autorigger. Meshy supplied the new automatic rig. The adapted candidates preserve the original fitted 64-joint rig, so they must not be described as successful fresh autorigs.
- Exact geometry preservation, reorder equivalence and visual quality are separate findings. A tolerant corner match establishes a skin-transfer correspondence; only restored original buffers can establish exact original-buffer preservation.
- Upstream landmark sampling covers six declared joints. The additional scanner evaluates all vertices, but it does not itself certify self-intersection, stance/sliding, transitions or rendered appearance. `anim_action_design` outputs landmark trajectories, not finished joint-animated GLBs.
- Four of the upstream gate's twelve inputs lack producers in the pinned implementation. Its aggregate `blocking: false` setting does not satisfy this project's approval standard. Missing evidence stays untested.
- **Approved scope:** frozen v4, the supplied Walk/Run loops and the four tested grounded offline transition conditions passed all mandatory checks. Motion **9.9/10** meets the project's **at least 9.9/10** requirement, and design **10/10** and motion both satisfy the user's **strictly above 9.0/10** gate. Other animations, engine locomotion and runtime replacement remain outside that approval.
- **Checkpoint requirements:** include the manifest-listed data and evidence archive with this code. With the installed Python dependencies and pinned img2 checkout, the builders and numerical verification are replayable without an installed skill. The active collision-review scripts still need their documented workspace setup. Retain rejected attempts and their evidence; do not replace the active game character based on this checkpoint.

This record contains public provenance and local artifact identities only. Service credentials, signed download URLs and private receipts are excluded.

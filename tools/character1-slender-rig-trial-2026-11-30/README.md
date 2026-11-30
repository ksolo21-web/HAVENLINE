# Slender Character 1: isolated rig work

**Current state: source A is selected and a separate 120-joint rig is built. All 4,239 scheduled poses of the seven-clip v07 export have been scanned. Actual hand sequences, bounded body motion and four grounded offline transitions have been reviewed, but the authored finger sidewalls still look flat in native PBR. UV, normal and the first interior-curvature diagnostics failed. A small rounded band across one actual cap/outer-surface join is now being tested. No whole-character approval or active game replacement has occurred.**

## Exact source and authorized scope

The selected Meshy asset is **Arctic Aviator**, task `01a011c7-d13a-74a3-aff4-45e8890012d9`: the taller, slender blue-coated character with brown gloves and knees. The original is `source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb`, SHA-256 `a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634`. Its bytes remain unchanged. Do not substitute candidate B or the compact Character1Fresh.

The Meshy connector retrieved the source but did not expose rigging. CLI authentication/network access and browser WebGL were blocked. There is no active device code or paid job. The working copy uses a locally authored skeleton, skin and animation, checked with the pinned img2threejs pipeline. It is not a completed Meshy hosted auto-rig, and Mixamo bind-axis compatibility has not been established.

The original fingers had shared inter-digit bridges. A bounded copy-only repair created six digit clefts and their interior walls. Original position/normal/UV rows, original faces outside the declared repair, embedded images and material definitions are preserved. Geometry parity with the entire original is intentionally not claimed after that documented hand repair.

## Current immutable inputs and exports

| Item | Exact identity and disposition |
|---|---|
| Repaired rest source | `local_rig/hand_repair_candidate_v02.glb`, SHA `fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929`; bounded topology/static preservation passed |
| Historical v05 | `local_rig/character1-slender-rig-v05.glb`, SHA `52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838`; rejected, retained for replay dependencies |
| Body trial v06 | `local_rig/character1-slender-body-trial-v06.glb`, SHA `c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8`; bounded five-clip body review scored 9.5/10, whole character unapproved |
| Combined v07 | `local_rig/character1-slender-rig-v07.glb`, SHA `7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f`; 120 joints, seven clips, complete numerical coverage; appearance blocked |
| UV-only trial v02 | `evidence/rig_v07/cap_uv_repair/v02/cap-uv-trial.glb`, SHA `f7816e3e6a611b7ba46518b8d93d74939781ae3147d58767f97dedd3952023a5`; exactly 1,390 added cap UV rows changed; failed native appearance |
| Closest outward normal trial v02 | `evidence/rig_v07/cap_normal_repair/v02/cap-normal-trial.glb`, SHA `415741740b4dc3e89bf99afe95338777eef3afb257b9b836aae32fce0d172c3f`; exactly 1,389 added normals changed; mechanical scope verified, native appearance failed at 7/10 |

V07's frozen input and merge report accidentally inherited a v06 body-only purpose annotation. `evidence/rig_v07/Candidate-Scope-Erratum.json` records that error without altering the frozen artifacts. All seven v07 clips require acceptance; the stale annotation does not approve any of them.

| Delivered motion under review | Actual scope |
|---|---|
| Walk, Run | In-place walk and selected moderate jog |
| WalkForward, RunForward | Explicit travel for contact evidence |
| FingerProbe | Each of ten digits curls independently and returns, followed by bilateral curl |
| HandRanges | Partial curl, padded-glove fist, spread, Index opposition, toward-Little opposition and wrist motion |
| DeepKneeProbe | Separate bilateral 115-degree knee flexion diagnostic |

Toward-Little opposition is meaningful CMC/segment motion, but literal thumb-to-Little pad touch and prop/tool interaction are not claimed. The old high-thigh Run remains rejected; the selected jog and low-thigh deep-knee probe do not certify arbitrary hip ranges.

## Verified work and remaining gates

The v06 body review inspected all 44 chronological view sequences (2,460 frames), a complete 1,543-pose whole-mesh scan, floor/loop neighborhoods, both deep knees, axilla strain and fixed-world foot-roll closeups. It retained small measured trouser overlaps as smooth compressed folds and the stretched underarm seam as continuous padded-coat deformation. Those findings are bounded practical dispositions, not a claim of mathematical zero contact or strain.

Builder and independent v06-to-v07 equivalence checks cover 95,749 referenced body rows and 172,271 non-hand triangles. Named skin columns, bind matrices and relevant motion are exact; current hand interactions still require fresh evidence.

V07 source parity and serialized payload checks pass. The assembler adds no discarded weight mass. The hand input uses 118 named joints, plus two elbow helpers in the combined rig. The fractional MCP Ring provenance guard passed 16 new checks and 13 legacy policy checks. No Ring1/2/3 repartition is allowed after live MCP helper mass.

The unchanged full-surface scan completed all 4,239 poses across all seven v07 clips, including every stored key and intervening gaps of at most 1/120 second. There are no failed samples, nonfinite positions/normals, degenerate faces or core coverage gaps. The 119 finite-footprint arithmetic gaps were all resolved in a separate 70-digit addendum. This establishes coverage, not automatic quality approval. Segment length is not penetration depth; an existing source pair is not automatically harmless.

Independent review covered all 12 serialized hand view sequences: 2,520 chronological captures plus exact phase closeups. Current local contact, PIP compression, Little-finger strain and wrist/forearm evidence have bounded nonblocking dispositions. There is no additional gross digit drag, detached wall, joint collapse, tear or temporal pop in that evidence. The authored cap appearance remains a separate failed gate.

The cap walls originally used one constant UV sample per slot. Continuous charts into an existing darker glove-leather patch improved that defect, but six native PBR views still exposed planar ribbons. Two normal trials changed only the added cap normals: a half blend, then the closest boundary match permitted by an outward face-dot constraint. Both failed appearance. Imported custom normals and smoothing were verified. Removing the normal map and using neutral rough gray still exposed the same bands; the defect therefore has a substantial surface-lighting or geometry component, with secondary texture mismatch.

The first posed-only interior-curvature experiment is frozen under `evidence/rig_v07/posed_cap_curvature/v01`. Its six first-camera native images failed appearance: zero-bevel refinement exposed broader flat ledges and 0.75 mm interior rounding added rough boundary shading. The native audit also found zero corner normals and float32 collapsed/reversed slivers. Those are separate defects; zero corner normals occurred on nondegenerate faces. Broader views and clearance scans were stopped and remain explicitly untested.

Independent boundary tracing measured 43.1–57.0-degree geometric corners at seven exposed, exactly joined boundaries. The failed outward interior bulge did not establish a tangent fillet. The next small test trims a 0.5–1.0 mm band straddling one Left Middle/Ring cap/outer join, preserving its band perimeter, functional pads, digit length and all outside geometry. A posed diagnostic cannot establish rest skinning or all-motion clearance. A successful result must be rebuilt in rest space with explicit changed-face provenance and retested throughout affected motion. Do not reduce finger range, pad placement or the 115-degree knee probe to conceal a defect.

The four declared Walk/Run transitions use a 0.20-second smoothstep local-TRS blend at starting phases 0 and 0.5, with independently advancing clocks and shortest-arc quaternion interpolation. Raw transition soles descend by 2.251–2.308 mm and fail the floor check. A separate, explicitly declared common world-Y sole lift removes that floor penetration without changing the GLB or relative geometry. The 156 raw whole-mesh poses and four direct grounded controls have complete numerical coverage. All four transitions have complete visual records: 2,040 paired raw/grounded frames, 80 videos, 120 sheets and 16 magnified sole pairs. All 51 actual chronological frames per case/view and their variable timestamps were verified. Independent temporal/contact review retained the four grounded offline transitions at 9.5/10, with all 156 grounded pose checks independently reproduced. No arbitrary blend, game-runtime or world-speed approval is implied.

Checkpoint transition arrays use a lossless 5,595,546-byte replay representation. An independent implementation reproduced all eight original NPZ containers, totaling 1,431,187,580 bytes, with exact complete-container hashes, array specifications, key order and ZIP CRCs. This is storage/replay verification, not motion approval.

A v07 native PBR batch terminated with exit 137 after 13 of 42 requested views. Its partial images are retained as diagnostics, not a completed native pass. Recovery uses smaller fresh-process batches. Exact final import, pose correspondence and material appearance remain required.

## Acceptance and resumption

Read `CURRENT-REPAIR-CHECKPOINT.json`, `critic_evidence/review-requirements.json` and `critic_evidence/hand-repair-acceptance.json` together. The latter requirements retain their historical status until the critic writes the new exact-candidate ledger; do not treat old failure labels as findings on a different export or old approvals as automatic transfers.

Required release: score strictly above 9.0, retain the established motion minimum of 9.5, and pass every mandatory part-by-clip and HD1–HD7 check. Missing evidence blocks release. Keep all failed alternatives and their precise scope; do not reduce finger or knee motion to hide a defect.

Next dependencies are the bounded edge-fillet diagnosis, a supported rest-space rebuild and affected motion retest, fresh textured playback/native checks of the exact final export, the independent final ledger and durable delivery. Unchanged evidence transfers only with exact preservation proof. Any retessellated outer-band triangle belongs in the changed-surface test set even if it remains coplanar at rest. The original source and active game remain unchanged throughout.

## Reproduction and storage boundary

Code lives on branch `art/character1-slender-rig-trial-2026-11-30` in `ksolo21-web/HAVENLINE`, under `tools/character1-slender-rig-trial-2026-11-30/`. GLBs, binary input arrays, images and detailed reports are separate checkpoint data; a code checkout alone is not the character asset.

The latest saved data base is Checkpoint03, SHA `5b4dc82220743c9538326a715f108d97d214a5477c3d7036a78aa15f0cb2e281`, preserved as three exact-byte transport parts after the single-file save failed during preparation. All three parts and the separate review addendum were saved successfully; `deliverables/repair-checkpoint-03-parts-library-upload-result.json` records their identities. Independent archive and transport integrity reviews scored 10/10, which does not approve the rig. The three parts reconstruct the exact 822,092,786-byte original ZIP with 26,301 entries. The addendum contains the later completed grounded-transition and archive reviews. The first posed curvature diagnostic and subsequent fillet work are outside these saved artifacts and must enter the next checkpoint. Checkpoint02 remains unchanged.

Reference pipeline: <https://x.com/NickDevFE/status/2095497040205631919>.

- Character plugin revision: `796dd9caf3f299958cf75b2294f54b37dc23ada9`.
- Harness revision: `76c6fd99912e4964c6df55dcfa25305eeb3db020`.
- Numerical tools use Python, NumPy, SciPy and Pillow. Native material inspection uses Blender 4.3.2 Eevee.
- The verified generic collision core uses conservative float64 AABBs, both triangles' edges, coplanar clipping and shared-boundary-only handling. Its tolerances are unchanged.
- Native capture resets unkeyed bones between actions and hides the floor for hand closeups. An old v04 pose-parity result does not approve the new export.

Do not overwrite frozen exports. Do not commit GLBs, credentials, private URLs, device codes, compiled libraries or live-session data into the code branch. Save source provenance, requirements, exact input/output hashes and the current blocked or untested state honestly.

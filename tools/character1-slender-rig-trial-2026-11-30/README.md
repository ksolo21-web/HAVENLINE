# Slender Character 1: isolated rig work

**Current state: source A is selected, a separate rig is built, and the combined v07 export is under review. The added finger-wall UVs have a visible appearance defect. An attributes-only correction is being tested. No whole-character approval or active game replacement has occurred.**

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
| Combined v07 | `local_rig/character1-slender-rig-v07.glb`, SHA `7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f`; 120 joints, seven clips, current whole-motion and appearance review |
| UV-only trial v02 | `evidence/rig_v07/cap_uv_repair/v02/cap-uv-trial.glb`, SHA `f7816e3e6a611b7ba46518b8d93d74939781ae3147d58767f97dedd3952023a5`; exactly 1,390 added cap UV rows changed, independent/native retest pending |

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

The unchanged full-surface scan is evaluating 4,239 poses across all seven v07 clips, including every stored key and intervening gaps of at most 1/120 second. Numerical contact events require actual surface and temporal classification. Segment length is not penetration depth; an existing source pair is not automatically harmless.

The flat cap-wall blocker is traced to one constant UV sample per slot. UV trial v01 made the Left walls too light. Trial v02 uses continuous perimeter/height charts into an existing darker glove-leather patch. It preserves all positions, normals, indices, skin, animation, original UVs, texture images and material definitions. If retained, create a new repaired rest source and a clean combined export. Transfer numerical evidence only through exact attribute-only verification; review the new textured appearance freshly.

The four declared Walk/Run transitions use a 0.20-second smoothstep local-TRS blend at starting phases 0 and 0.5, with independently advancing clocks and shortest-arc quaternion interpolation. Raw transition soles descend by at most 2.308 mm. A separate, explicitly declared common world-Y sole lift removes that floor penetration without changing the GLB or relative geometry. The 156 raw whole-mesh poses and four direct grounded controls have complete numerical coverage; rendered transition/contact approval remains pending. No arbitrary runtime blend is certified.

A v07 native PBR batch terminated with exit 137 after 13 of 42 requested views. Its partial images are retained as diagnostics, not a completed native pass. Recovery uses smaller fresh-process batches. Exact final import, pose correspondence and material appearance remain required.

## Acceptance and resumption

Read `CURRENT-REPAIR-CHECKPOINT.json`, `critic_evidence/review-requirements.json` and `critic_evidence/hand-repair-acceptance.json` together. The latter requirements retain their historical status until the critic writes the new exact-candidate ledger; do not treat old failure labels as findings on a different export or old approvals as automatic transfers.

Required release: score strictly above 9.0, retain the established motion minimum of 9.5, and pass every mandatory part-by-clip and HD1–HD7 check. Missing evidence blocks release. Keep all failed alternatives and their precise scope; do not reduce finger or knee motion to hide a defect.

Next dependencies are the UV component/native decision, completion and classification of current physical-surface and HandRanges evidence, any supported final attribute-only rebuild, exact numerical transfer verification, fresh textured playback/native checks, declared transitions, the independent final ledger and durable delivery. The original source and active game remain unchanged throughout.

## Reproduction and storage boundary

Code lives on branch `art/character1-slender-rig-trial-2026-11-30` in `ksolo21-web/HAVENLINE`, under `tools/character1-slender-rig-trial-2026-11-30/`. GLBs, binary input arrays, images and detailed reports are separate checkpoint data; a code checkout alone is not the character asset.

The latest saved data base is `Slender-Character1-Repair-Checkpoint-02-Unapproved.zip`, SHA `bde08c372aed08308123f85c6e555d03d10e12153ab2615b4f4cf2b0603f53d1`. It predates the final hand components and v06/v07 work. Checkpoint03 is being assembled; an inventory draft is not a saved archive. Follow the latest receipt for durable state.

Reference pipeline: <https://x.com/NickDevFE/status/2095497040205631919>.

- Character plugin revision: `796dd9caf3f299958cf75b2294f54b37dc23ada9`.
- Harness revision: `76c6fd99912e4964c6df55dcfa25305eeb3db020`.
- Numerical tools use Python, NumPy, SciPy and Pillow. Native material inspection uses Blender 4.3.2 Eevee.
- The verified generic collision core uses conservative float64 AABBs, both triangles' edges, coplanar clipping and shared-boundary-only handling. Its tolerances are unchanged.
- Native capture resets unkeyed bones between actions and hides the floor for hand closeups. An old v04 pose-parity result does not approve the new export.

Do not overwrite frozen exports. Do not commit GLBs, credentials, private URLs, device codes, compiled libraries or live-session data into the code branch. Save source provenance, requirements, exact input/output hashes and the current blocked or untested state honestly.

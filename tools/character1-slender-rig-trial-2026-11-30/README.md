# Slender Character 1 — isolated rig work

**Status: source A selected; a separate local rig exists; current v05 is rejected and repairs are in progress. No quality approval or active-game replacement.**

## Source and route

Selected Meshy asset: Arctic Aviator, task `01a011c7-d13a-74a3-aff4-45e8890012d9`, the taller blue-coated character with a brown belt, five-digit gloves and knees. Original SHA256: `a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634`. Original bytes remain unchanged. Do not substitute candidate B or the compact Character1Fresh.

The hosted connector retrieved the source but did not expose rigging. CLI authentication/network access and browser WebGL were blocked. There is no active device code and no paid rigging task. Do not restart failed authentication flows from stale instructions.

The copy uses an **offline-authored custom humanoid rig**, validated with pinned img2threejs tools. This is not a Meshy auto-rig or a verified Mixamo-axis skeleton. The original fingers were physically fused, so the copy received a bounded inter-digit topology repair. Original position/normal/UV rows, retained original faces outside the six slots, images and materials are preserved. Newly tessellated slot walls and caps are documented. Whole-original geometry parity is intentionally not claimed afterward.

Current repaired static source: `hand_repair_candidate_v02.glb`, SHA256 `fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929`. It has185,450 triangles,104,416 referenced accessor rows and92,709 welded positions. Static topology passed; motion quality did not.

## Current candidate and blockers

Frozen `character1-slender-rig-v05.glb`: SHA256 `52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838`. Payload: `local_rig/repaired_rig_v03_correctives`. It has78 joints, including ten sleeve/hem/thumb/knee supports, and six clips:

| Clips | Scope |
|---|---|
| Walk, Run | In-place locomotion cycles |
| WalkForward, RunForward | Explicit travel for contact measurement |
| FingerProbe | Isolated articulation of all ten digits, then bilateral curl |
| HandRanges | Bounded open, partial curl, spread, opposition and wrist diagnostics |

Exact repaired-source geometry, attributes, rest transforms, image bytes and materials passed parity. There are zero unbound referenced vertices and zero authored IK overreach samples. Prior large finger tears, a major coat fold, sampled walk underarm contact and transition armpit discontinuities were repaired.

**v05 still fails.** Hips-parented hem translation pulls against the connected trouser return: recorded edges stretch from8–11mm to110–136mm. Thumb opposition and some elbow/knee folds remain. A virtual cross-section limb-weight proposal clears16 prior elbow/knee pairs but is not an approved exported replacement. Garment and thumb experiments must be combined and retested on new frozen bytes.

The current checkpoint, critic requirements and complete ledger govern resumption. Old scores never transfer. Missing evidence blocks approval. Required pass is strictly above9.0, retaining the established motion minimum9.5, with every mandatory check passed.

## Reproduction and data boundary

Code is saved on `art/character1-slender-rig-trial-2026-11-30`. GLBs, binary weights/motion arrays, source landmarks, images and reports are separate checkpoint data. A repository checkout alone does not contain those large files; a manifest describing missing bytes is not the asset.

Original data archive: `Slender-Character1-Preflight-Checkpoint-2026-11-30.zip`, SHA256 `a885d086c2df51fcc9b91524a10a5d807cdc2505d4b4462d7383511ce9fd7bf1` (110,262,033 bytes).

Historical work archive: `Slender-Character1-Work-Checkpoint-v03-Not-Approved.zip`, SHA256 `f518ec1dd96c557a12502cb1c97158e7432f8df6406b8323db6d5cc47373b98c` (60,782,851 bytes). It does not contain v05 repairs. Follow the latest artifact manifest for newer data.

Build order: verify exact source and measured landmarks; recover/rebuild bounded hand repair; build skeleton; transfer original body heat and topology-owned digits; apply reviewed garment mask and weight refinement; author motions; export to a new GLB path; check parity, exact failed poses, multi-angle full cycles, contacts and transitions; repair and retest. Never overwrite frozen candidates.

v05 ownership: `evidence/hand_weights/v02b/ownership.npz`, SHA256 `7d2f2855c252112627cbc695d10ae44f50a4158931795c4a9cb31125cd86336e`.

v05 garment mask: `evidence/garment_fit/garment-mask-v01.npz`, SHA256 `9cff3cba0fc231bb7b2575f757b6d37fc76f9eda793048005200d184be77612e`. Its static coverage is verified; its v05 deformation fails.

## Validation scope

Original reference: <https://x.com/NickDevFE/status/2095497040205631919>.

- img2threejs character plugin revision: `796dd9caf3f299958cf75b2294f54b37dc23ada9`.
- Harness revision: `76c6fd99912e4964c6df55dcfa25305eeb3db020`.

Python needs NumPy, SciPy and Pillow; native PBR inspection uses Blender4.3.2 Eevee. Native capture resets unkeyed bone transforms between actions and removes the floor from hand closeups. Earlier blank hand captures are invalid. All corrected v04 native hand poses were independently checked against all referenced vertices of the pinned evaluator within0.45 micrometres.

`triangle_collision.py` contains the verified generic intersection core, extracted without the old compact-character CLI/hardcoded hashes; provenance records exact function AST equality. Tests use conservative float64 AABBs, both triangles' edges, coplanar clipping and a shared-boundary-only distinction. Intersection segment length is not penetration depth.

The offline mixer tests Walk↔Run at phases0 and0.5, a0.20s smoothstep blend, shortest-arc local quaternion interpolation and independently advancing clocks. Raw and explicitly grounded results remain separate. Grounding is a declared common vertical translation and cannot repair relative collisions or strain. No arbitrary runtime blending or game integration is certified.

No GLB, credential, device code, private URL, compiled library or live session data belongs in the code checkpoint. Preserve the original source and active game throughout this isolated work.

## Post-v05 repair checkpoint

See `CURRENT-REPAIR-CHECKPOINT.json` for the exact pending state. The latest exported GLB is still rejected v05; newer trials are not an approved replacement.

A continuous source-space hip field now preserves the fused original coat without new intersections across 482 Run/Walk samples at 240 Hz. The independent review supports this bounded repair: the previous hard crotch boundary is smoothed, and the three remaining pairs are exact original-source fabric folds with no visible growth. The old high-thigh Run remains rejected; a more natural moderate jog and a separate 115-degree knee probe have distinct scopes.

The Right Ring-only 40/24 mm profile clears its target in 54 sampled poses, while functional thumb opposition and neighboring root-cap clearance remain active hand blockers. Run trial 02 has a bounded independent contact/style pass with its measured near-contact deformation disclosed. Shoulder/elbow helper trials and functional hand repairs are not integrated. Failed garment-separation prototypes are retained only as diagnostics. No new quality score, game replacement or release is implied.

Current code includes explicit float64 coercion at the triangle narrowphase entry. Its arithmetic and tolerances are otherwise unchanged; all 9 synthetic and conservative-broadphase checks pass. The original extraction AST comparison predates that documented precision guard.

## Current body/hand integration checkpoint

The latest exported trial is `character1-slender-body-trial-v06.glb` (`c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8`), with 90 joints. It is explicitly unapproved. Its five body clips are undergoing dense and independent visual review; old hand clips in this trial remain rejected/untested. The later functional HandRanges keys, PIP endpoint review and root-web proposals are separate inputs, not an approved delivered rig. Read `CURRENT-REPAIR-CHECKPOINT.json` for exact current scope and blockers; historical sections above describe superseded trials. Checkpoint02 has been saved and independently verified, but predates the later hand and v06 work.

# Slender Character 1: fresh Meshy rig preflight

Status: **source selection and Meshy CLI connection required; no new rig submitted or approved.**

This isolated art experiment prepares a genuine new Meshy auto-rig of a copy of the taller Character 1 with modeled fingers and knees. It does not modify a production asset, activate a Havenline runtime workstream, or reuse the earlier compact character's rig-quality scores. Both downloaded originals remain byte-identical.

## Source choice

| Candidate | Appearance | Source task | Height in source units | Triangles | Bytes |
|---|---|---|---:|---:|---:|
| A | Bright blue, brown waist belt, stylized face | `01a011c7-d13a-74a3-aff4-45e8890012d9` | 1.901645004749298 | 180,532 | 49,634,344 |
| B | Darker blue, no waist belt, narrower appearance | `01a011c6-d9b7-7e97-b4d2-0ff0efe7a5eb` | 1.9007880091667175 | 178,816 | 56,897,136 |

Both have actual four-finger-and-thumb glove shapes and visible knee regions in multi-angle source renders. Neither has a skin or animation. Source identification remains ambiguous; the owner must choose A or B from the comparison images. Static anatomy does not establish successful articulation. Exact hashes, dimensions, image hashes, and limits are recorded in `source_identity/`.

The image evidence and unchanged GLBs are separate data artifacts. No GLB, image, compiled library, private download URL, session file, or device code is included in this code checkpoint.

## Code provenance and reproducible setup

The pipeline originated from the linked post: <https://x.com/NickDevFE/status/2095497040205631919>. Reusable img2threejs tools were recovered byte-for-byte from `ksolo21-web/HAVENLINE`, commit `7bddca4e99489e7695e004c09f2fa66d26ad3537`, folder `tools/character1-img2-rig-trial-2026-11-29`. Git blob IDs and SHA256 values are in `evidence/setup/code-recovery.json`. The prior source-specific builders remain reference material only.

The recovered bootstrap checked out these exact upstream revisions successfully in the new scratch workspace:

- `img2threejs-plugin-character`: `796dd9caf3f299958cf75b2294f54b37dc23ada9`.
- `img2threejs-harness`: `76c6fd99912e4964c6df55dcfa25305eeb3db020`.

New code in this folder is limited to the source identity/anatomy inspector and two render drivers. Shared code is referenced from the preceding committed experiment rather than duplicated. To reconstruct the scratch runtime from a repository checkout, copy this folder and the data archive into a fresh work directory, then copy the following files from the preceding experiment's `pipeline_tools/` into the new work directory's `pipeline_tools/`:

```text
bootstrap_img2.py
img2_adapter.py
validate_img2_adapter.py
conservative_aabb.py
conservative_aabb.cpp
deps/PROVENANCE.json
deps/render_glb.py
deps/release_gate.py
```

From that new work directory, run:

```bash
python pipeline_tools/bootstrap_img2.py
python pipeline_tools/img2_adapter.py --help
python pipeline_tools/inspect_glb_source.py source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb source_identity/candidate_a --expected-sha256 a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634
python pipeline_tools/inspect_glb_source.py source/01a011c6-d9b7-7e97-b4d2-0ff0efe7a5eb.glb source_identity/candidate_b --expected-sha256 8edcf7d234333320fcfbde985d25c5f2169b9912f384ad4a3d81fce2646e0743
```

Python dependencies include NumPy and Pillow. The Blender driver requires Blender with glTF import and Eevee. It accepts a model, output directory, expected hash, and optional measured crop JSON. The CPU identity driver intentionally targets these two frozen source hashes and measured crops. Its current external dependency is the installed `character-rigging-critic/scripts/render_glb.py` and a locally compiled `pipeline_tools/source_identity_raster.so` built from that skill's `raster.cpp`; see `evidence/setup/readiness.json` for paths and hashes. No installed skill was modified. This is an explicit environment dependency, not a claim that the CPU driver runs from this folder alone. Its base-texture raster views do not certify PBR appearance.

## CLI and connection checkpoint

This run installed Meshy CLI **0.8.5** with Node **24.22.3**. The previous experiment found 0.8.8 available; no version change beyond the documented 0.8.5 install was made here. An optional upgrade can be evaluated before future Meshy work, separately from character quality.

The single attempted device login expired with `oauth_timeout`. A subsequent documented `meshy auth status --format json --no-update-check` returned `authenticated: false`. No second login was started. When the owner is ready, start a fresh device flow, keep that same CLI process alive while the owner connects, and then require `authenticated: true` and `verified: true` with a successful status exit before any submit:

```bash
meshy auth login --device --format json --no-update-check
meshy auth status --format json --no-update-check
```

Confirm the CLI account matches the hosted Meshy account using identity returned by supported CLI/account operations. A matching credit balance alone is not identity proof. Do not inspect or copy credential files. If the CLI cannot expose sufficient identity, keep the account-match prerequisite unresolved rather than assuming it.

## Concrete fresh-rig settings and resume boundary

Private prepared request files for A and B use their actual hosted GLB URL and these settings:

- `animation_type: biped`.
- `skeleton_template: mixamo`.
- `include_fingers: true`.
- `height_meters`: the exact selected source height in the table above.
- No texture override, so the source's authored texture/PBR information is retained as input.

CLI 0.8.5 has no named skeleton/finger flags; its documented `--data @file.json` route supplies these API fields. Do not silently disable fingers after a failure. The original files remain unchanged and the new rig must be a separate output.

The current official rigging API permits remote HTTP(S) GLB inputs up to 400 MB and up to 380,000 triangles. Both sources are below the face cap. The CLI's separate local upload cap is 50 MiB: A fits; B exceeds it. B therefore uses the documented remote `model_url` route, preserving its exact geometry and textures without size-driven remeshing or decimation. Signed URLs remain private and may need refreshing before resumption. The source-facing +Z assumption must remain tied to actual front-view evidence.

After the owner selects one source and the CLI connection/account match is verified, the authorized parent can submit exactly one selected payload. For example, **only if A was selected**, the prepared command is:

```bash
meshy rigging create --data @private/candidate_a_rig_request.json --async --operation-id slender-c1-candidate-a-fresh-rig-2026-11-30 --format json --no-update-check
```

For B, use its corresponding private file and a distinct stable operation ID. Keep receipts private, retain the task ID, and poll the submitted task instead of repeating creation. At the docs checked during preparation, automatic rigging costs 5 credits and finger bones do not add a surcharge. No paid Rigging Check or animation request was used for this preflight. Begin review with the bundled rig/Walk/Run outputs.

## Required work after real output exists

Freeze the selected source geometry/material/image fingerprints, and retain exact raw Meshy outputs. Inspect the actual returned hierarchy, fingers, knee placement, bind transforms, joint sets, and weights. The old `preserving_meshy_rig.py` hardcodes its earlier source hash, node indices, root, and 28-joint layout; it is **not a working adapter for either current source**. Do not merely replace its hash. Any necessary preservation adapter must be derived from the new rig's anatomy, hierarchy, and measured correspondence.

Then apply the relevant pinned img2 extraction/measurements and actual whole-skin checks at at least 120 Hz. Inspect complete cycles, transitions, feet/toes, knees, every finger, garment deformation, and contact/intersections with meaningful camera angles and closeups. Any geometry reordering must be measured honestly; no false raw-order parity pass. The missing skin on the unrigged intake is expected source state, not a rig pass. Fresh independent critic evidence and all mandatory checks are required before quality approval; no old score is inherited. No Godot integration is included in this preflight.

## References checked

- Rigging API: <https://docs.meshy.ai/en/api/rigging>.
- API pricing: <https://docs.meshy.ai/en/api/pricing>.
- Meshy generation skill, `references/setup.md` and `references/animation.md`, read during this task.

The two blocking prerequisites remain explicit: **A/B source choice and verified CLI connection to the same Meshy account**.

# Offline source-preserving rig tools

The selected source is A, `a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634`. These tools create and measure a locally authored custom humanoid rig. **No Meshy auto-rig service job is involved.** Bone labels alone do not prove Mixamo bind-axis or retarget compatibility.

## Verified environment

Blender 4.3.2 is available with Rigify and glTF export. Python has NumPy, SciPy, and Pillow; ffmpeg and g++ are available. The selected model is a single unrigged indexed triangle primitive with embedded textures. Its original 100,351 vertices, 180,532 triangles, source-coordinate rest pose, normals, UVs, material objects, and original binary bytes are preserved by append-only export. The floor remains the original minimum Y unless the review explicitly chooses another plane.

The pinned img2 runtime is the same one documented in the experiment README. `evidence/offline_source_freeze` holds the actual upstream source freeze and fingerprints, not a synthetic approximation. The absence of a skin in this source is an expected intake state.

## Input contract

`offline_rig_export.py SOURCE RIG_JSON OUTPUT` requires a new output path. `--overwrite` can replace a prior trial output, but the source path is always protected.

`rig.json` has the following structure:

```json
{
  "source_sha256": "exact selected source SHA256",
  "weights_npz": "weights.npz",
  "animations_npz": "animations.npz",
  "joints": [
    {"name": "Hip", "parent": null,
     "rest_translation": [0, 0, 0],
     "rest_rotation": [0, 0, 0, 1], "rest_scale": [1, 1, 1]}
  ],
  "clips": [
    {"name": "Walk", "times_file": "walk_times", "channels": [
      {"joint": 0, "path": "rotation", "values_file": "walk_hip_rotation"}
    ]}
  ]
}
```

Rest translations/rotations/scales describe **global transforms in the original source coordinates**. The builder's planned rest axes are identity. The exporter derives each node's local TRS and computes inverse bind matrices as inverse joint world × source mesh world. Clip values are **local** TRS. Quaternion order is XYZW. Clip time arrays start at zero and increase after float32 conversion.

`weights.npz` contains `joints`, a uint16 array `[original_vertex_count,4]`, and `weights`, a finite nonnegative array of the same shape whose row sums are within 2e-6 of one. Vertex order must be the original order. `animations.npz` contains named time and value arrays referenced by the JSON. Every channel in a clip uses that clip's time array. Supported interpolation is LINEAR or STEP. Source skinning, morphs, compression, multiple instances/primitives, and sheared/reflected joint rest matrices are rejected explicitly.

Do not overwrite materials to achieve a skinning result. The exporter retains the entire original BIN chunk as a prefix and appends joint indices, weights, inverse binds, times and channel samples. It records the input hash, output hash, joint-node map and local-authoring provenance in a sidecar report.

## Mechanical validation already executed

A two-joint fixture uses rotated/translated rest frames and a known local translation. The fixture is deliberately **not a character rig or a deliverable**. Independent GLB evaluation measured maximum rest error 2.3842e-8, halfway error 2.0862e-8 and endpoint error 2.3842e-8 in source units. The pinned upstream comparison reports exact source preservation, including raw geometry accessors, materials, images and mesh rest transform.

The full-skin scanner evaluated that fixture at 120 Hz (121 poses), found zero separation among all 10,645 original coincident-position pairs, and correctly exposed its intentionally non-looping 0.1-unit endpoint displacement and severe discontinuous deformation. A successful export test is not a motion-quality pass.

Reproduce the fixture in a new output directory:

```bash
python pipeline_tools/validate_offline_export.py source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb --out evidence/new-mechanical-fixture
```

## Validate the real candidate

```bash
python pipeline_tools/img2_adapter.py compare candidate.glb --source-evidence evidence/offline_source_freeze --out evidence/candidate-parity
python pipeline_tools/offline_skin_scan.py source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb candidate.glb --out evidence/candidate-skin --rate 120 --require-clips Walk Run FingerProbe
python pipeline_tools/img2_adapter.py measure candidate.glb --landmarks evidence/candidate-landmarks.json --height 1.901645004749298 --rate 120 --out evidence/candidate-img2-motion
```

The upstream landmark file maps `hip`, `head`, `hand.l`, `hand.r`, `foot.l`, `foot.r` to actual exported node indices. Those six points are only a subset of the rig. The skin scanner evaluates every vertex in every clip at at least 120 Hz, reports bind residuals, weight normalization, all original coincident-point separations, edge length ratios, floor extrema, maximum speed and loop endpoint/finite-difference velocity mismatch. These are numerical observations; they do not approve contact, appearance, collisions or anatomy.

Optional `--semantics FILE.json` accepts `{"fingers":{"left.thumb":["Thumb1.L","Thumb2.L","Thumb3.L"]}}` and equivalent entries for all ten digits. It checks actual direct parent chains and nonzero weight coverage. Missing mapping remains untested, and a name/chain check alone does not establish correct finger articulation.

Review the complete Walk and Run loops and their transitions, plus ten separate finger pulses with the other digits held and a curl/open state. Independent rendered review must cover both hands, knees, toes, boots, clothing, floor contact and self-intersections. Preserve failed trials. No critic score or approval from the earlier compact character applies here.

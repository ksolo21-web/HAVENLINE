# Bounded hand topology repair contract

The original selected source remains `a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634`. Detailed cross-sections found broad shared surfaces between adjacent digits, beyond the proposed PIP/DIP stations. Visual finger silhouettes did not establish independent finger topology. This repair therefore intentionally changes only bounded hand geometry on a separate copy; it is not an exact whole-source geometry preservation result.

The modeler owns the actual slot clipping, cap construction, topology decisions, and visual repair. `encode_repaired_glb.py` owns encoding and bounded preservation integrity. The input is unrigged, unanimated, with one identity-transformed indexed triangle primitive and float32 POSITION, NORMAL and TEXCOORD_0. It refuses unsupported attribute loss or source overwrite.

## NPZ input

| Key | Shape/type | Meaning |
|---|---|---|
| `removed_face_ids` | `[K]` integer | Unique original triangle row IDs to replace. |
| `new_positions` | `[M,3]` float32 | Added source-coordinate positions. |
| `new_normals` | `[M,3]` float32 | Explicit unit normals, including cap normals. |
| `new_uvs` | `[M,2]` float32 | Added UV rows using the existing material/images. |
| `new_faces` | `[T,3]` integer | Global vertex IDs: original rows `0..N-1`, added rows `N..N+M-1`. |
| `new_vertex_source_face_ids` | optional `[M]` integer | Original donor triangle for source-interpolated rows, or `-1` for authored inner-wall rows. |
| `new_vertex_barycentric` | optional `[M,3]` float | Donor barycentrics; finite zero rows are permitted for authored vertices. |

The optional provenance arrays must be supplied together. For donor rows, POSITION and UV are checked against barycentric interpolation, with at most 2e-6 absolute residual after float32 storage. New cap normals are deliberately authored, not falsely certified as unchanged outer-surface normals.

## Scope JSON

```json
{
  "source_sha256": "exact source SHA256",
  "method": "bounded convex-slot clipping with authored cap walls",
  "regions": [
    {"name": "left_hand", "bounds_min": [0.70, 0.40, -0.15], "bounds_max": [0.89, 0.51, 0.05]}
  ]
}
```

The coordinates above illustrate the schema, not an approved final repair extent. The modeler must supply the actual reviewed boxes. Every removed triangle and every added triangle must lie wholly within one declared region, allowing 1e-7 source units for float32 boundary rounding. A region declaration is not an anatomical judgment; independent review must confirm its bounds and the resulting visible changes.

```bash
python pipeline_tools/encode_repaired_glb.py original.glb repair.npz scope.json repaired-copy.glb
```

The encoder retains the complete original BIN chunk and every original geometry accessor row as exact prefixes. It keeps every nonremoved triangle triplet, its index encoding, winding, and relative order. The selected source's original material/image/texture/sampler objects and embedded image bytes remain unchanged. New geometry data is appended, then the primitive references the resulting combined arrays. A previous output can be replaced with `--overwrite`; inputs are always protected.

## Integrity and review

The `.repair-integrity.json` sidecar records source/output/patch/scope/tool hashes; original binary and attribute-row preservation; exact retained face triplets; all outside-region faces retained; all removed and added faces in scope; original material metadata/image hashes; added/removed counts; and barycentric residuals. `.repair-face-map.npz` preserves retained/removed source face IDs and actual referenced vertex IDs. Exact-position and 1e-7-quantized edge-incidence statistics expose boundary/nonmanifold/duplicate triangle observations. They do not substitute for collision or visual review.

`strictOriginalWholeMeshParity` is **false** for a changed hand patch, even when bounded preservation integrity passes. A rig built on the repaired copy must use that repaired copy's hash as its immediate source and pass a separate exact geometry comparison. Keep the original-source-to-repair proof and repaired-source-to-rig proof distinct, linked by hashes. Never replace the original source freeze with the repaired freeze.

Original hand rows made obsolete by face removal remain unreferenced. Renderers ignore them. Build heat-weight solves on referenced vertices/groups so zero-degree obsolete rows cannot cause singular systems; unused rows can have normalized Hip weights. `offline_skin_scan.py` excludes these rows from visible-surface, seam and finger-weight-coverage metrics while recording their count.

The encoder is tested using a real hand triangle subdivided at its barycenter, plus a deliberately wrong region that must be rejected. That is a mechanical integrity fixture, not the final hand repair. Actual caps, gap widths, normals, texture appearance, web shape, independent finger pulses and full motion remain subject to fresh review.

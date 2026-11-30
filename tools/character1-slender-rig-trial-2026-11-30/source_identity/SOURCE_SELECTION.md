# Taller Character 1 source comparison

## Finding

Both downloaded Meshy sources match the broad description of a tall character with modeled fingers and visible knee regions. The supplied description does not uniquely select one. Candidate A is the bright blue, belted, stylized variant; candidate B is the darker, unbelted, more realistically proportioned variant. A concrete source choice remains required before submitting a new rig job.

This is a source-identification result. Neither GLB contains a skin or animation, and no rig-quality approval is implied.

## Actual source identity

| Candidate | Meshy task | SHA256 | Vertices | Triangles |
|---|---|---|---:|---:|
| A | `01a011c7-d13a-74a3-aff4-45e8890012d9` | `a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634` | 100,351 | 180,532 |
| B | `01a011c6-d9b7-7e97-b4d2-0ff0efe7a5eb` | `8edcf7d234333320fcfbde985d25c5f2169b9912f384ad4a3d81fce2646e0743` | 334,427 | 178,816 |

## Render evidence and anatomy observations

Six full views per source were rendered and inspected: front, back, left, right, front three-quarter, and rear three-quarter. Actual top and underside views of both hands show four modeled glove fingers and a separate thumb on both candidates. B has wider visible finger gaps, while A's fingers sit closer together. This does not prove articulation, clean joint topology, or independent-finger rig support.

The knee front and side views show raised pads over the trouser knee regions in both candidates. The legs have full-length upper and lower regions, unlike the earlier compact character. These are static, unrigged models, so successful knee bending remains untested.

There are 28 CPU renders in total: 12 full-body views, 12 hand views, and four knee views. The source-identification review inspected all 12 full views, eight top/underside hand views, and all four knee views. Four extra hand edge views are available but are not needed to distinguish the source. Two separate Blender front renders corroborate appearance.

Comparison sheets:

- `previews/source-body-comparison.jpg`: front and front three-quarter, A left and B right.
- `previews/source-hand-comparison.jpg`: both hands, top and underside, A left and B right.
- `previews/source-knee-comparison.jpg`: knee front and side, A left and B right.
- `previews/source-side-back-comparison.jpg`: back, both sides, and rear three-quarter.

Individual views and camera/hash manifests are in `previews/candidate_a/cpu_identity` and `previews/candidate_b/cpu_identity`. The CPU renderer uses the actual source mesh, UVs, normals, and base texture; this evidence is not a full PBR certification.

## Preservation and next step

Both source SHA256 values were verified after rendering and remain unchanged. Each contains ordinary uncompressed accessors, one mesh, three embedded images, no skin, and no clips. Neither source has been submitted for rigging. The former compact Character1Fresh has not been substituted.

Choose A or B from the actual comparison images, then continue the fresh Meshy rig copy once the parent task's connection blocker is resolved. Preserve the chosen exact hash in all rigging provenance.

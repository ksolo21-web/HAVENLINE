# Grounded offline transition review

**The bounded build and independent numerical retest passed.** Four 0.20-second transitions were evaluated at 120 Hz: Walk→Run and Run→Walk, each beginning at locomotion phase 0 or 0.5. Each contains 25 sampled poses, including both endpoints.

This is a separate **offline review mixer**. It does not change either GLB, bake transition clips, modify the original diagnostic, or integrate Godot/runtime behavior. The original ungrounded diagnostic remains preserved as failed generic-mixer evidence.

## Correction and measured result

The original diagnostic’s `mix_pose` function is extracted unchanged. Its local-TRS blend and phase/cadence logic run first. The prescribed correction then adds the same scalar to every vertex’s Y coordinate; X, Z and normals remain unchanged.

For `x = 0.0001 - raw_min_y` and `a = 0.00025`, the lift is zero for `x <= -a`, `(x+a)^2/(4a)` within the transition band, and `x` for `x >= a`.

| Transition | Initial phase | Lowest raw floor | Maximum lift | Lowest corrected floor | Endpoint lifts |
|---|---:|---:|---:|---:|---:|
| Walk→Run | 0.0 | −2.481085 mm | 2.581085 mm | 0.100000 mm | 0 / 0 |
| Walk→Run | 0.5 | −2.478472 mm | 2.578472 mm | 0.100000 mm | 0 / 0 |
| Run→Walk | 0.0 | −4.208502 mm | 4.308502 mm | 0.100000 mm | 0 / 0 |
| Run→Walk | 0.5 | −4.196576 mm | 4.296576 mm | 0.100000 mm | 0 / 0 |

The numerical minimum is `9.999999999999983e-5` metres; the difference from 0.1 mm is floating-point roundoff. The independent verification used a `1e-14` metre arithmetic tolerance.

## Independent numerical verification

The separate pipeline reviewer recomputed all 100 source and candidate raw poses and normals from the original diagnostic and checked:

- Exact equality between recomputed raw data and the archived float64 data.
- Exact agreement with the original diagnostic’s float32 candidate position archives.
- Exact equality of the corrected positions to an independently evaluated prescribed formula.
- Identical source/candidate lift at every pose.
- Exactly zero lift at every endpoint.
- Unchanged X/Z coordinates and normals.
- Relative-geometry residual no greater than `2.22e-16` metres.
- Matching values and first derivatives at both formula junctions.
- Unchanged GLBs, original diagnostic and archived evidence.

Independent report SHA-256: `e613091d9048fa6c9c6d675f3ee6f7b36153f18891c9625e144ea9cc99b7cd82`.

## Transition self-clearance

A separate collision pass tested all 100 corrected poses. It compared the 2,992 potentially affected triangles against all 25,333 triangles using the conservative float64 AABB hierarchy and the bidirectional/coplanar narrow phase.

It found **zero candidate crossing, contact or area-overlap events, zero new pairs and zero increases in shared-event extent**. Every omitted vertex exactly matched the source at the same blended pose. The source had 27 event occurrences in the Run→Walk phase-0.5 condition, absent from the candidate. No degenerate pairs were left unclassified.

Uniform translation preserves relative self-clearance. This test does not convert pre-existing source contacts on unchanged surfaces into an absolute collision-free claim.

## Rendered evidence

The artifact folder `/dev/shm/5965ad90f4e4-v4-grounded-transitions` contains:

- 400 actual candidate PNG frames: all 25 poses × four transitions × four views.
- 16 complete frame sheets and 16 videos at 120 frames per second.
- 12 corrected-source side comparisons at start, middle and end.
- Float64 raw/corrected source and candidate pose archives for all 100 poses.
- The source/candidate metrics, independent numerical report and transition collision report.

Views are front, side, legs front and legs side. The renderer’s world-floor line remains fixed at Y=0. The grounded mid-transition leg views were inspected during the build. The independent visual critic receives the full sequences and determines the visual acceptance outcome separately.

## Reproduce and limits

```bash
python pipeline_tools/grounded_transition_review.py
python pipeline_tools/verify_grounded_transition_arrays.py --manifest /dev/shm/5965ad90f4e4-v4-grounded-transitions/manifest.json --out /dev/shm/5965ad90f4e4-v4-grounded-transitions/independent_numeric
python pipeline_tools/grounded_transition_collision_scan.py
```

The original diagnostic and its renderer dependencies remain in `critic_evidence`. The lift helper is `pipeline_tools/review_grounding.py`.

The lift is C1 as a function of the raw minimum height. A minimum over moving vertices is not necessarily C1 in time; no broader time-trajectory guarantee is claimed. The checks cover these four explicit transitions at sampled poses. They do not establish every phase combination, continuous-time floor/clearance guarantees, or world-speed foot-contact behavior in an engine.

Candidate GLB SHA-256: `0a164a31f353e4b249e9084e27100fb76e200b3a81396c9dd4c01f4c864d6f75`.

Source GLB SHA-256: `639be377fe8d492370ff1e636ede6003f72b412addcdd769776f20c485b3b5e4`.

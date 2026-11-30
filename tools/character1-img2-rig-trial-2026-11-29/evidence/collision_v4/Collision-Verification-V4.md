# Character 1 V4 — source-relative surface collision verification

**Result: PASS for the sampled collision regression gate.** The candidate did not introduce or enlarge any surface intersections at the 204 tested Walk and Run poses. This is one numerical acceptance gate; it does not replace the independent visual review.

## Frozen assets

- Source: `source_assets/repo_Character1Fresh.glb`, SHA-256 `639be377fe8d492370ff1e636ede6003f72b412addcdd769776f20c485b3b5e4`.
- Candidate: `meshy_output/havenline-character-copy/adapted_candidate_v4/Havenline-Character1-Img2-Adapted-Copy-v4.glb`, SHA-256 `0a164a31f353e4b249e9084e27100fb76e200b3a81396c9dd4c01f4c864d6f75`.
- Source and candidate bytes were unchanged by the scan.

## Coverage and findings

| Check | Evidence | Result |
|---|---|---|
| Full cycles at 120 Hz | 114 Walk poses; 90 Run poses; both endpoints included | PASS at sampled times |
| Changed geometry against the complete model | 2,035 potentially affected vertices and 2,992 triangles checked against all 25,333 triangles | PASS |
| Conservative proposal coverage | Float64 closed AABB hierarchy, including coplanar and duplicate triangles; brute-force equivalence and end-to-end synthetic cases | PASS |
| Actual intersections | Both edge directions; coplanar convex clipping; shared-boundary-only contacts distinguished from interior crossing | Zero candidate events |
| Unchanged geometry omitted from repeated intersection checks | Every omitted vertex compared exactly with source at every tested pose | Exact equality |
| Shared-event extent regression | No candidate/shared events in changed scope; all contacts on omitted faces retain identical coordinates and extents | No increase |
| Original overlaps in changed scope | Source had 16 Walk and 69 Run event occurrences; these were absent in V4 | Resolved in tested poses |
| Degenerate pairs | None left unclassified | PASS |

The only modified animation channels are left forearm and both hand rotations in Walk and Run. V4 restored the original right forearm rotation in both clips. The original 64-joint skin, tailored boot/garment controls and lower-body motion are retained. The final copy is a bounded adaptation of the fitted source rig using Meshy motion; it is not represented as a successful fresh Meshy auto-rig.

## Why the last correction was needed

V3 passed the coarse arm-versus-torso screen but the dense scan found eight new pairs in one right forearm sleeve patch. At Run 0.633333333 seconds, the source had no intersections in the affected scope while the candidate had three. One pair had a 21.281 mm intersection segment; a witness vertex lay only 12.89 micrometres across the opposing local plane. The segment length was not a penetration depth. The same patch also enlarged an existing intersection segment by 1.815 mm at another phase.

All six affected faces had right forearm/upper-arm/chest influences and no hand influences. Restoring only the original right forearm track restored their ten unique vertices exactly at the recorded witness times and preserved the hand adaptation. The V4 full-cycle retest found no remaining regressions.

## Original surface contacts remain explicit

The original character contains intersecting/folded surfaces in the coat, head and boot fleece. The supplemental baseline report examines the entire original mesh at rest and two focused poses and supplies face IDs, weights and intersection positions for independent visual interpretation. Original does not automatically mean intentional or approved.

Those original contacts outside the modified surface scope retain exactly the same geometry at every scanned pose. No claim is made that the entire original or final model has zero overlaps, or that every original overlap has been classified as intentional.

## Limits

- This is a discrete 120 Hz test, not a continuous-time swept collision proof.
- Position classification tolerance is 10 nanometres; shared-boundary classification uses 20 nanometres.
- Intersection segment length is not volumetric penetration depth.
- The scan does not certify a positive global clearance distance.
- Visual quality, source-layer interpretation, motion transitions and engine/export behavior remain separate acceptance evidence.

## Reproduce

From the workspace root:

```bash
python pipeline_tools/verify_v4_collision_revision.py
python pipeline_tools/full_surface_delta_scan.py --candidate meshy_output/havenline-character-copy/adapted_candidate_v4/Havenline-Character1-Img2-Adapted-Copy-v4.glb --expected-sha256 0a164a31f353e4b249e9084e27100fb76e200b3a81396c9dd4c01f4c864d6f75 --out /tmp/havenline-rig-current-evidence/full_surface_v4/complete_120hz --mode full
```

The evaluator uses the pinned task's GLB CPU pose evaluator from the character-rigging critic skill. The conservative AABB helper is compiled locally from `pipeline_tools/conservative_aabb.cpp` by the accompanying Python wrapper. All original and candidate files are read-only inputs.

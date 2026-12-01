# Completed reference package checkpoint

Package: `havenline-compact-attachments-2026-12-01`  
Branch: `art/compact-conveyor-attachments-2026-12-01`  
Base: `172d3b56efe86f0c3c1436f2428781d43639f0da`

## Frozen scope

Five machines / 13 target ports; one storehouse clearance study; four supplied originals preserved. Recipes and exclusions are in [REQUIREMENTS.md](REQUIREMENTS.md). Compact source is `b3da3c639c068aeb4b19f037a602d5d5f6ba5aee`; PR #121 machine appearance is `49fc94f64fd9486cfc05a5de7a0adf72b743378d`. All metre positions are authored targets. No native/runtime approval is claimed.

## Dependency-aware milestones

| Milestone | Dependency | Current evidence / state |
|---|---|---|
| 1. Pin sources and resolve changed recipes | Current GitHub state and brief | Source refs, hashes and audit saved under `sources/`; current user recipes control. |
| 2. Define metre contract and material targets | Milestone 1 | `PORTS.json`, `PORTS.svg`, `REQUIREMENTS.md` and `PBR_MATERIAL_TARGETS.json` authored. |
| 3. Complete six selected static groups | Milestones 1–2 | All six selected image groups completed: four new machine sheets plus supplied food/doorway sheets. |
| 4. Independent visual review, fixes and retest | Frozen candidate images and documentation | 6/6 groups and 66/66 mandatory static checks passed. Seventeen identified defects resolved; current per-dimension scores 9.9–10.0. Exact image hashes are frozen in `SELECTED_RENDER_MANIFEST.json`. |
| 5. Freeze identities and publish branch | All applicable mandatory checks passed | 47/47 artifact checks passed. Earlier attempts are recoverable at `bc0862fb95b9e8161049b66e2bd1c0231c3e1f8e` and `141414911933b87413cf6d4496e8972e5ef39392`. Published content commit `1846bab1761ff183086024851fdf9a418002ca37` has the exact reviewed tree `a7e9905c31f4e59574d57b5e763ee48dc39d680b`. Root remote file readback passed 15/15 checks; independent publication readback passed 13/13 checks, including all eight deliverable rasters, unchanged main and no PR. |

## Acceptance checklist

- [x] Identify compact source commit and machine-appearance source commit.
- [x] Record the current recipes, levels, excluded equipment and precedence over old labels.
- [x] Define 13 ports with X/Y/Z positions, height and machine-face direction in metres.
- [x] Distinguish authored metre targets from native measurements.
- [x] Specify doorway 1.688 → 2.120 m, 0.432 m raise and same 1.90 m figure.
- [x] Preserve the four supplied originals under `provided/` with source metadata.
- [x] Finalize all four missing machine sheets.
- [x] Independently inspect full sheets, opposing views and closeups for all six groups.
- [x] Resolve every mandatory defect and record fresh retest evidence.
- [x] Freeze selected-file hashes and current independent review evidence.
- [x] Verify all gallery links and the JSON / Markdown / SVG port agreement.
- [x] Verify changes are confined to this new reference package and authorized navigation.
- [x] Push only the new branch; verify its remote commit and image identities.
- [x] Confirm no PR was opened and no merge or main update was executed.

## Delivery evidence and resumption

Reference delivery is complete. The published and independently verified content commit is `1846bab1761ff183086024851fdf9a418002ca37`. The subsequent receipt/checkpoint closeout preserves every image, port, gallery and requirements identity; its only changes are this status page and the four remote verification records below. These receipts bind the immutable content commit, rather than claiming to verify their own later commit.

- [Root direct remote download verification](reviews/REMOTE_DELIVERY_VERIFICATION.json): 15/15 file identities passed, including all eight delivered raster files.
- [Independent remote publication review](reviews/REMOTE_PUBLICATION_REVIEW.json): 13/13 checks passed.
- [Independent content reads](reviews/REMOTE_PUBLICATION_READS.json) and [independent branch / PR reads](reviews/REMOTE_PUBLICATION_REF_READS.json): raw evidence bound by the independent review.

Main remains at `172d3b56efe86f0c3c1436f2428781d43639f0da`. No PR was opened and nothing was merged. No selected-image repair remains. The current package contains selected images, supplied originals and useful review closeups; rejected full sheets remain recoverable in the pinned Git history.

For any later revision, preserve the frozen requirements and source pins, reopen affected approvals, and record fresh evidence against the changed file identities. Native mesh, material-map and runtime implementation remain outside this reference-sheet delivery.

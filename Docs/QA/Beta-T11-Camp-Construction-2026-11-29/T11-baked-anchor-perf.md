# Isolated T11 camera CPU cost and geometry parity

**Outcome:** 65/65 control, 83/83 baked-plus-cue candidate, and 9/9 matched layouts. This is a Godot 4.7.2 headless CPU diagnostic on the paid-conveyor QA scene, not an Android frame-time, thermal, visual, collision-traversal, or release result. No native runtime code, saves, price or availability were changed.

The earlier baked rectangle removed one full geometry scan but left an independent 83,571-vertex sweep in status-card reflow. The measured candidate reuses the exact projected world rectangle for both call sites, mapping it with the real orthographic camera's per-axis unprojection. This bypass applies only to the source-pinned bound mesh and an axis-aligned pixel mapping; otherwise the existing pixel oracle is used. The projector uses the four exact support vertices only when both camera and mesh bases match the bake; all other verified poses use the complete offline 326-vertex hull. In this composed harness only one evaluation took the four-point route; most targeted moving-pose samples used the hull. Unknown or changed resources go through the exact full scan, an absent mesh produces no old rectangle, and discontinuity invalidates the cache. The probe explicitly tested an altered mesh with the same vertex count and an in-place changed fallback mesh.

The parent harness verifies the starter GLB bytes. At attach, the adapter hashes the packed imported position stream and checks the count and byte width before admitting supports; it does not accept a Boolean or caller-supplied hash as geometry evidence. Admission is included separately to show the first-use cost rather than reporting only a hot lookup.

| Isolated segment | Existing scan | Baked plus cue |
|---|---:|---:|
| Verified admission + first projection (one combined observation) | 0 + 17.522 ms | 8.113 + 0.019 ms |
| Actual-basis moved-pose projection, 36 samples (p50 / p95) | 17.349 / 17.774 ms | 0.048 / 0.068 ms |
| Alternate-basis moved-pose projection, 36 samples (p50 / p95) | 17.403 / 27.391 ms | 0.049 / 0.062 ms |
| Steady projection cache, 256 samples (p50 / p95) | 0.001 / 0.001 ms | 0.001 / 0.001 ms |
| Steady combined camera + status-card callback, 256 samples (p50 / p95) | 23.909 / 25.840 ms | 0.220 / 0.300 ms |

Timings are sequential separate processes in this environment and not a guarantee; UI scope is one particular stand point in the cold-paid fixture. First projection was measured after prior scene setup and is not application loading, total attach or import time. Millisecond values are converted from native microsecond samples. First-iteration raw data preserves the separate earlier projection-only attempt, where unchanged status-card reflow still performed its full pass. The baseline and optimized calls used the same real Objective controller and unchanged camera-fitting solver.

## Fit and negative evidence

All 9 layout states matched between processes: expanded or compact native Objective, Escape restoration of the exact status-card anchor, re-entry, final state, and both 1×/2× requested zooms under Inner 2184×1968 and Cover 1080×2520. All nine fitted with no sampled HUD/shelter/player overlap under the tested fixture masks. Actor projection was identical and the largest rectangle-coordinate delta was under 0.0006 logical px. The candidate's independent original native per-vertex rectangle witness differed by under 0.00061 px. Native touch lifecycle, no extra debit, and the exact paid test save hash were checked by the parent harness and runner. These are projected bounds and safe-area parity, not continuous navigation or physics-geometry certification.

## Source and replay

- Base commit: `49a58f76e8907424de1682a355c25de02cb7e721`; all 797 tracked non-QA runtime files were byte-compared to Git blob IDs.
- The existing camera stack, combined Objective harness and baked manifest/source were compared to exact Git blobs, including manifest blob `632b368b1a16050bd4ec13d2766a00fa5f49ddfb` and imported-position SHA-256 `2215bae6853b7561ae330c2639c6d52a644ca6175d40913b45f10b795e90f830`.
- With an already imported private baseline Level1 project, put the two new scripts in `tests/`, the exact authored starter at `tests/fixtures/t11_shelter/Havenline-T11-Starter-Shelter-Detail.glb` (from `Docs/Design/CampShelter/2026-11-29/`), and use that baseline's checked-in supports. Set `T11_PERF_PROJECT` and `T11_PAID_FIXTURE`. Run `bash Performance-baked-anchor/run.sh full baked-cue`. The runner makes and removes separate marked scratch copies and refuses any fixture other than the byte-pinned synthetic input.
- `compare.py` compares raw logs; its phase-one historical comparison also consumes `phase1-receipt.json`. The final machine receipt contains both full sample arrays, counters, geometry, source SHA-256 values and exact checks.

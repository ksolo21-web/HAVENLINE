# T01 selected beta recheck

The runtime reviewed here is `43707b2`. The live west replay reached all eight planned waypoints, pinch reached 2×, and the same harvested tree returned after five seconds. The in-game footage records 180 frames at fixed 60 Hz simulation from standing, falling and credit of the live wood source. The movie raster is 1280×720. Six separate stills were recorded at native 3840×2160. [Exact candidate](https://github.com/ksolo21-web/HAVENLINE/commit/43707b205226e39b17d26e4c04113db843a1953b) · [Runtime route](Traces/witness.json) · [Motion receipt](Traces/motion-frame-trace.json)

## Independent geometry and continuity

C2 passed on this exact source with unrounded scores of geometry contact 10, clipping seams 10, intentional gap integrity 10, cross view integrity 10. The review includes unmodified frames at each of the three reproduced fall poses, distinct west and east gameplay views and original reference pixels. [Original C2 session](C2-independent-session.json) · [Canonical validation](C2-validation.json)

C1 remains open on the same exact source. The independent scores are reference fidelity 9.4, visual language 9.5, cross view consistency 10. [C1 record](C1-critic-record.json) The more heavily reshaped candidate was rejected independently. A separate prototype explores more even snow lighting and darker shelves with deeper cuts. [Rejected candidate evidence](https://github.com/ksolo21-web/HAVENLINE/blob/review/beta-t01-bank-refinement-2026-11-28/Docs/QA/Beta-T01-Bank-Refinement-2026-11-28/REVIEW.md)

## Exact candidate performance

The selected source was exercised at native 3840×2160 Ultra. The private signed arm64 package measured 299.28 MB using the active delivery roster. Peak host process usage was 2637.78 MiB, the renderer estimated 1021.73 MiB of textures, and peak draw count was 487.

Worst-scene rendered main-thread p95 CPU was 837.47 ms on Mesa llvmpipe, against the 10 ms requirement. The frame includes software graphics work on the main thread. The canonical quantitative gate returned the findings below. [C6 result](Performance/selected-quantitative-gate.json)

- process_memory_mb must be finite, nonnegative and <= 2560
- cpu_frame_ms must be finite, nonnegative and <= 10.0

The scoped accessibility safeguard previously passed 249 checks on this same runtime. The full native 4K motion approval, rendered CPU acceptance and owner sign-off remain open. The normal regression baseline still tracks the extreme warehouse display-count assertion outside T01. [Exact-source accessibility receipt](../Beta-T01-Strict-Review-2026-11-28/PresetSwitch/accessibility-gate.json)

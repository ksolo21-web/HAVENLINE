# T11 camera entry CPU budget diagnostic

The exact mesh envelope is cached, but its first projection was still happening on inspection entry. This profiler attaches a test-only decorator, exercising the same 69 touch/keyboard, applied 2× framing and restoration assertions over the four synthetic Fold7 Cover/Inner Standard/Large combinations. The existing ordinary harness retains its original default decorator; the added method is an opt-in test seam.

| Headless Linux Godot 4.7.2, microseconds | Lazy entry | Precomputed at fixture attach |
|---|---:|---:|
| Active camera callback maximum | 17,658 | 815 |
| Active callback p95, 314 samples per mode | 330 | 346 |
| Strict fit search p95, 310 samples per mode | 60 | 70 |
| Geometry projection maximum, four builds per mode | 17,231 | 17,768 |
| Attach callback maximum | 29 | 17,802 |

The precompute shifts work into fixture setup, it **does not remove** the projection cost. In a real build any similar warm-up must run during a controlled load point rather than during a gesture, purchase, or frame transition. Keep asset/source and camera basis validity checks. Both isolated modes passed 69/69. The ordinary max 1,726 µs outlier in the prewarm run is retained in the receipt; p95 was 141 µs compared with 134 µs baseline.

The sample is one scoped, fresh-process route per mode on the same Linux workspace, not a claim about shipping FPS, GPU/Android, asset load/reveal, universal thresholds, or the final combined test. See [raw percentile receipt](Camera-entry-budget-receipt.json). No shipping camera changed.

To reproduce, use the [previous camera replay](Live-inspection.md) with script qa_t11_inspection_camera_perf.gd. Run a fresh profile each time, then repeat with --t11-perf-prewarm added after the profile argument.

# T11 exact-asset headless ingest and residency audit

One serial fresh Godot process per case and round, rotated by a deterministic seed. Shell usage: `python benchmark.py run-v1 7` (creates a new output folder, refuses collisions). It runs only with a marked disposable profile, no booted camp, persistence, renderer, GPU, or Android process. Python verifies the artifact digests up front; Godot then uses the same runtime `GLTFDocument.append_from_file()` → `generate_scene()` → scene attachment path as the T11 placement QA. Fresh process means cold engine/import state, **not** cold disk; the OS page cache is not dropped. Rounded p95 nearest-rank of only seven samples is the observed maximum, not a release SLO. Cases:

- Idle engine (process-start/startup RSS control)
- Exact textured starter (standalone)
- Exact textured final reinforced shelter (standalone)
- Exact authored construction components (standalone)
- Intermediate held as final is prewarmed; then intermediate freed
- Intermediate freed and settled before final import starts

Ingest timers use monotonic µs and isolate parse, scene generation and attachment. Settled RSS samples come from Linux `/proc/self/status`, and kernel `wait4` reports process high-water RSS. RSS after free is not proof resources remain live: the scene, imported meshes, standard materials, and tracked PBR textures have separate weak-reference retirement checks. GPU texture allocation, asynchronous frame hitches, draw calls and gameplay memory require separate tests in the integrated build and Android device. Total live triangles and compressed GLB source bytes are bound by decoded geometry and file digests, not misstated as GPU/decoded resident memory. Raw logs plus aggregate and per-sample data stay in the output folder.

The historical repo comparator at `a820713324fc70e401fb847a8963197939395f2d:tools/havenline/task11/benchmark_shelter_import.py` established SHA pinning, fresh per-sample project/profile, native runtime import with `GLTFDocument`, and per-child `wait4` RSS. This experiment preserves those controls and adds staged overlap/retirement and idle control. Historical load excludes tree attachment; use current parse+generate component sums when making a direct historical comparison.

## Outcome
All 42 fresh processes completed. Seven measurements per mode mean the reported nearest-rank p95 is the largest observed sample, not a device or shipping percentile.

| Exact import, measured clean run | Ingest p50 / p95 | Kernel peak RSS p50 / p95 |
| --- | ---: | ---: |
| Starter, 107,996 triangles | ~256 / 297 ms | ~134.5 / 134.6 MiB |
| Reinforced, 124,440 triangles | ~248 / 456 ms | ~147.9 / 148.0 MiB |
| Construction stages, 10,092 triangles | ~7.0 / 7.9 ms | ~64.4 / 64.5 MiB |
| Phase plus prewarmed final | See machine receipt for both imports | ~149.4 / 149.5 MiB |
| Retire phase before importing final | See machine receipt for both imports | ~149.2 / 149.4 MiB |

Holding the small phase asset briefly during handoff did not meaningfully reduce or amplify the peak in this sample; retiring it first saved only about 0.2 MiB at the median peak, but can leave a visual gap if the final is not prepared. Aim to import/prepare **one** final mesh before the confirmation/reveal path, then free interim resources immediately after the exact final is shown. A one-final prewarm cap is a proposal, not an implemented runtime feature. No claim about rendering memory, full-camp frame budget or Android. [Exact raw sample arrays and phase metrics](T11-shelter-residency-audit.json).

For replay from GitHub, stage the three exact GLBs at the paths relative to the benchmark folder's parent listed in `benchmark.py`: starter from the T11 CampShelter design root, final from `reinforced-review/`, and phases from the T11 QA `Reinforced-construction-phases/` folder. Copy the benchmark with its `probe/` directory; do not point it at a player save. It checks each digest before running.

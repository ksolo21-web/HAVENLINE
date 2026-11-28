# T01 strict beta review

Reviewed candidate `f74c96f` against the current acceptance policy using Havenline's installed pine assets. The repair appends staggered trees to the northwestern bank, softens the bank material and fades a foreground pine as a whole when it crosses the player or survivor. The two runtime changes are isolated on this review branch. [Candidate](https://github.com/ksolo21-web/HAVENLINE/commit/f74c96f4f6dd27c5a728076377befaa0b81a4169) · [Acceptance policy](https://github.com/ksolo21-web/HAVENLINE/blob/a4e643aeb563b6f9cfda8b840c0651d13326eec8/Docs/Production/REFERENCE_ACCEPTANCE_POLICY.json)

## Independent critic

| Lane | Result | Unrounded scores out of 10 |
| --- | --- | --- |
| C1 | FAIL | reference fidelity 9.8, visual language 9.9, cross view consistency 10 |
| C2 | FAIL | geometry contact 10, clipping seams 9.9, intentional gap integrity 9.8, cross view integrity 10 |

The review retains the frozen inputs and original judgments for both candidates. The reference manifest includes locked A5/B2 canopy crops, locked B6 founding pixels, the B5.4–6.6 archived excerpt and the pinned owner wood and forest/lake renders. The style and shipping gates continue to require exact 10 for applicable dimensions, full whole-frame evidence and owner sign-off. [Baseline inputs](Baseline/visual-input-index.json) · [Repair inputs](Repair/visual-input-index.json)

The independent late-fall finding was reproduced at the same three simulation ticks with the original opaque material. Rendering both sides of the falling crown and lip removed the see-through wedges in the control. The [matched views](FallControl/comparison.jpg) and [state trace](FallControl/fall-control.json) record that diagnosis.

The west replay reached all eight planned waypoints and completed the live harvest. Wood rose from 7 to 13 on pickup. The same pine returned after 5 seconds and became a live source when the player returned. The portrait founding and east encounters exercised distinct routes and retained the existing gameplay camera. The 53-frame 4K sample and complete 180-frame 1280×720 capture ran at fixed 60 Hz simulation. These samples document pose and transitions in software rendering. The 4K excerpt covers 0.883 seconds and the full sequence covers three seconds. [Gameplay evidence](Repair/visual-input-index.json)

## Performance replay

Four workloads covered the founding clearing, western grove, east crowd and south gate. Native output raster was 3840×2160 in Mesa llvmpipe, using the production settings for each tier. Peak counters describe submitted work in these samples. Texture memory is the renderer's estimate and RSS is the host process high-water mark. Software submission durations are diagnostic because the 720p evidence capture shared the host during some samples.

| Preset | Render scale | Peak draws | Peak submitted primitives | Texture MiB | Peak RSS MiB |
| --- | --- | --- | --- | --- | --- |
| Ultra | 1 | 480 | 735,664 | 1,021.7 | 2600.2 |
| High | 1 | 481 | 679,883 | 895.7 | 2462.1 |
| Low | 0.75 | 477 | 612,349 | 804.7 | 2133.0 |

Worst headless p95 tick wall time was 8.795 ms. The replay retains each scene and engine timing. Full native CPU/GPU frame time and the exact packaged download size require additional evidence. The canonical quantitative C6 gate recorded the findings below. [Raw performance replay](performance-replay.json) · [Quantitative gate](performance-c6-quantitative-gate.json)

- process_memory_mb must be finite, nonnegative and <= 2560
- missing metric storage_download_mb
- missing metric cpu_frame_ms

## Accessibility and regressions

The scoped accessibility safeguard passed with 249/249 assertions across simulated and software-rendered cases. The checks covered 48 dp touch targets, Large HUD, right-side joystick, captions, reduced motion and touch resumption across phone, tablet and Fold layouts. [Results](accessibility-replay.json) · [Safeguard](accessibility-gate.json)

The related regression suite continues to report the known warehouse overflow display-count assertion. The forest, tree return, perimeter, worker harvest, camera, touch, navigation and session suites passed. [Regression results](Regression/suites.tsv)

The draft task plan now records gameplay and strict critic review, repairs and replay, and task-level performance and accessibility for each task. The cumulative performance run and combined playable test app are scheduled every ten completed tasks. [Draft task plan](https://github.com/ksolo21-web/HAVENLINE/pull/109)

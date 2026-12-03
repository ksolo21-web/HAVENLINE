# World 1 software-GL timing triage

Partial #143 [run 47148965128](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128), candidate `eadf5818c2ffd9a84243e7784f68f995e2e65a14` against the workflow's earlier runtime baseline `08797b9`. This records the six failed profiles available at the 12:17 PM ET check, not the eventual matrix total. All six downloaded ZIPs matched the API SHA-256 digests. The published draw counts agree between revisions in all six; all 24 same-worker wall-time metric checks in those cells passed.

| Opening profile | Fixed budget metric | Baseline observed | Candidate observed | Limit |
|---|---|---:|---:|---:|
| [l2-High-cover-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15752871021) | process_ms | 7,824.551 | 7,880.179 | 6,901.055 |
| [l2-High-cover-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15752871021) | physics_process_ms | 99.517 | 99.951 | 97.935 |
| [l7-High-inner-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15751424537) | physics_process_ms | 91.46 | 99.949 | 97.298 |
| [l2-Low-inner-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15751373900) | process_ms | 5,511.892 | 5,326.616 | 4,985.76 |
| [l2-Low-inner-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15751373900) | physics_process_ms | 111.3 | 102.465 | 93.188 |
| [l7-Low-cover-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15751212163) | process_ms | 5,294.471 | 5,345.237 | 4,810.509 |
| [l7-Low-cover-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15751212163) | physics_process_ms | 96.835 | 101.165 | 93.212 |
| [l1-Ultra-inner-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15750253879) | process_ms | 5,146.888 | 5,144.209 | 4,514.604 |
| [l1-Ultra-inner-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15750253879) | physics_process_ms | 107.44 | 109.994 | 104.088 |
| [l3-Ultra-inner-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15750247349) | process_ms | 8,505.854 | 8,407.719 | 6,835.148 |
| [l3-Ultra-inner-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15750247349) | physics_process_ms | 104.618 | 119.72 | 85.146 |

Ten of eleven exceeded fixed limits on both revisions. Only Level 7 High/inner physics crossed from below to above its existing cap (91.460 vs 99.949 ms against 97.298 ms). This is an observed tail sample, not proof of a repeatable regression. Retest that cell first, pairing alternating baseline/candidate runs with the same capture conditions, and keep the published ceiling and work sample identical. Compare repeat distributions and physics load. Physical Fold7 frame time remains a separate release gate. No workflow or budget edits.

## Completed at 12:47 PM ET check

GitHub's 66 **measurement** jobs finished 58 pass / 8 fail; the separate discovery job passed and the aggregate gate failed. The remaining two failed ZIPs also matched their published digests. Their draw counts matched between revisions; all eight matched-worker wall comparisons passed.

| Opening profile | Fixed budget metric | Baseline observed | Candidate observed | Limit |
|---|---|---:|---:|---:|
| [l9-High-cover-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15752883768) | process_ms | 7,084.416 | 7,096.902 | 6,294.591 |
| [l3-Low-cover-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15751549681) | process_ms | 5,491.245 | 5,453.196 | 4,743.995 |
| [l3-Low-cover-opening](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47148965128/artifacts/15751549681) | physics_process_ms | 90.463 | 93.923 | 93.587 |

Final classification: 12 of 14 fixed-budget breaches were already present on the paired baseline. Two crossed the limit only on the candidate: Level 7 High/inner physics (91.460 → 99.949 ms vs 97.298) and Level 3 Low/cover physics (90.463 → 93.923 ms vs 93.587). Retest both; Level 3 is only 0.336 ms over its limit. These software-GL observations do not establish a device regression or a device pass. No limits changed.

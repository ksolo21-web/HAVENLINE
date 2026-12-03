# World 1 level data: post-merge verification

Tested `main` at [`c7749ca`](https://github.com/ksolo21-web/HAVENLINE/commit/c7749caf08782ef60b9bf2b00eb3a3816e540236), the [PR #118](https://github.com/ksolo21-web/HAVENLINE/pull/118) merge. The upstream economy [#122](https://github.com/ksolo21-web/HAVENLINE/pull/122) and early data [#119](https://github.com/ksolo21-web/HAVENLINE/pull/119) were already merged. Independent verification was made in a detached checkout; this note does not touch main, workflows, game runtime, or published data.

| Exact command | Result |
| --- | --- |
| `python3 Data/levels/verify_world1_l01_l10.py` | `RESULT: PASS` (20 PASS lines, including L1–10 and G-M2) |
| `python3 Data/levels/verify_world1_l11_l50.py` | `RESULT: PASS (31/31 guards)` |
| `python3 Data/levels/test_world1_l11_l50.py` | `RESULT: PASS (133/133 tests)` |

The joined verifier pins all four inherited #119 files byte-for-byte to `cf506113`. The combined 50-level CSV is byte-identical to the preceding `2a94f59d` draft. Both JSON level arrays likewise match after excluding the per-row `t85_source` attribution string. Level 10 remains a 353-bundle fuel depot and cargo apron; the garage and truck stay at Level 27.

These are data and schema checks, not gameplay. [Draft #142](https://github.com/ksolo21-web/HAVENLINE/pull/142) separately has the hosted Levels 1–10 campaign run. The [earned Level 11 resources check](https://github.com/ksolo21-web/HAVENLINE/tree/101c274c80ee10106cbf6eb2e37cf32a997e5755/Docs/QA/World1-Earned-Level11-Energy-2026-12-03) used staged interaction positions, not a completed Level 11 or a continuous walking route.

# Level 1 High/cover: separate a red limit from a gameplay regression

Exact [PR #138](https://github.com/ksolo21-web/HAVENLINE/pull/138) head `e389b353f04d777f6c0f3bcd2bb9c1aa41749d03`. Both runs leave the Level 1 software-renderer gate at 11/12. The opening High/cover cell remains **red**, and the disposition of a gameplay change is **inconclusive**. The published numbers and the two hosted logs do not measure physical Fold7 speed.

| Hosted retry position | Base min–max (ms) | Candidate min–max (ms) | Frozen 81.548 ms limit |
|---|---:|---:|---|
| [First job](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47014171269/job/143940377196) | 63.245–64.171 | 54.003–89.810 | Base stays below; candidate max fails by 8.262 |
| [Second job](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47014171269/job/143948537938) | 89.259–100.065 | 98.303–99.077 | Every base and candidate sample exceeds limit; candidate max is 0.988 lower than base max |

Both logs show 644 draw calls and 538,979 primitives before and after. That does not prove matching physics performance. [The comparator](https://github.com/ksolo21-web/HAVENLINE/blob/e389b353f04d777f6c0f3bcd2bb9c1aa41749d03/tools/havenline/perf/run_level_profiles.py#L314) pairs wall-clock medians on the worker but still judges each candidate's largest engine physics reading against a single absolute cap. [The workflow](https://github.com/ksolo21-web/HAVENLINE/blob/e389b353f04d777f6c0f3bcd2bb9c1aa41749d03/.github/workflows/havenline-level1-perf.yml#L102) runs all base launches before all candidate launches; a matching host ID does not cancel drift with time, heat or contention. If the candidate check exits nonzero, the previous-budget comparison can also be skipped by `set -e`; a missing secondary report is not a green check.

## Suggested next witness without changing the cap

- Repeat High/cover on a stable runner with the same imports, route, warm-up, and isolation. Alternate a pinned base and candidate, counterbalancing which comes first. Retain per-launch data and both absolute reports even after a gate failure.
- Report **absolute status** and **paired change** independently. If the base itself breaches the cap, the release gate stays red; record an unqualified runner, not a proven candidate regression. If a qualified base passes and a candidate reproducibly breaches, investigate the candidate. Do not recalculate the threshold from the failing run.
- Validate the eventual combined game on physical Fold7 separately (cold open, operating camp, closed/open screens, through fold/unfold and a sustained run); do not infer any FPS or 4K certification from llvmpipe metrics.

Nine checks of source, budget and published arithmetic passed. No game code, budgets, or workflows changed.

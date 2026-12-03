# Android CI: capacity assertion can disappear behind timeout

Draft [#133](https://github.com/ksolo21-web/HAVENLINE/pull/133), exact audit SHA `2f32fbd9bc18ff4e7f8477e76fa8c4ebbeca6a25`. Packaging is disposable CI, not a signed owner upgrade or Fold7 playtest. The earlier [run 47007682005](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47007682005) built successfully; its gate rejected a capacity pass at 173.26 seconds because it expected a failure. Aggregate: 78 pass, 58 quarantined, one unexpected across 136. The candidate changes only this manifest slot to allow a clean timeout or pass; the [replacement run](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47014077267) was pending when inspected.

## Independent local replay

All 6 checked-in runner unit tests passed. I also ran the **exact new runner** against a fake Godot process with the **same verdict fields and types** as the capacity suite. This is deterministic testing of the runner, not evidence that the hosted game failed this way. The real [capacity test at lines 99–103](https://github.com/ksolo21-web/HAVENLINE/blob/2f32fbd9bc18ff4e7f8477e76fa8c4ebbeca6a25/HavenlineLevel1/tests/qa_player_carry_capacity.gd#L99-L103) emits `passed:false` before awaiting audio cleanup and exiting. The runner's [classifier/timeout override](https://github.com/ksolo21-web/HAVENLINE/blob/2f32fbd9bc18ff4e7f8477e76fa8c4ebbeca6a25/tools/havenline/level1/run_level1_suites.py#L137-L198) sees a non-empty `failures` array, not that boolean. With no exit code after timeout, the observed failing verdict is dropped.

| Fake capacity execution | Result | Gate marks unexpected |
|---|---|---|
| `passed:false` then timeout | QUARANTINED/TIMEOUT | **No (reproduced false negative)** |
| `passed:true` then timeout | QUARANTINED/TIMEOUT | No (not proof of a clean exit) |
| No verdict then timeout | QUARANTINED/TIMEOUT | No (allowed by candidate) |
| `passed:false`, normal nonzero exit | FAIL | Yes |
| `passed:true`, normal zero exit | PASS | No |

### Reproduce locally

Put this file next to the pinned `run_level1_suites.py` in its normal repository path and execute with Python. All output and child data stay in one temporary directory.

```python
from pathlib import Path
from tempfile import TemporaryDirectory
from run_level1_suites import run_suite

with TemporaryDirectory() as tmp:
    root = Path(tmp)
    fake = root / "fake-godot"
    fake.write_text(
        '#!/usr/bin/env python3\n'
        'import json, sys, time\n'
        'name = sys.argv[-1]\n'
        'failed = "bad" in name\n'
        'if "silent" not in name: '
        'print(json.dumps({"phase":"earn","units_per_material":2500,'
        '"checks":{"fuel exact balance":not failed},"passed":not failed}),flush=True)\n'
        'if "slow" in name: time.sleep(10)\n'
        'sys.exit(int(failed))\n'
    )
    fake.chmod(0o755)
    for case in ("bad_slow", "good_slow", "silent_slow", "bad_fast", "good_fast"):
        row = run_suite(root, case, str(fake), root, {
            "status": "timeout_override", "timeout_seconds": 1,
        })
        print(case, row.status, row.raw_status, row.unexpected)
```

Suggested acceptance: if structured capacity verdict has `passed:false`, mark unexpected even if killed during cleanup; keep timeout without a failure verdict separately reported and never credit it as a pass. Retain the two normal exits, current raw error control and both clean/failed-verdict timeout controls. Do not weaken other checks, change a workflow, or merge on this receipt alone.

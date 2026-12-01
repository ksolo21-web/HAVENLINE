# Camp Move warm receipt costs: count, cache match and encoding

Evidence only. Start from the disposable game and earlier timing patch at `e5db5fc32c2911e4d526450997b8b94fdaf08bdb`. Apply the additional `timestamps.patch` there only via `patch -p0`; do not patch the active project. Reuse its `run.sh` and `probe.gd`, run three times with each profile (no flag and `--heavy`) and name the logs light-1 through light-3 and heavy-1 through heavy-3. Run `python3 compare.py LOG_DIRECTORY`. The last successful worker block before POSITIONS is the Camp Move under test; earlier writes warmed the same save store. All six saves moved exactly once and reopened correctly (108 assertions).

Desktop medians, in milliseconds. Validation columns are paired run sums across both native restores. Cache comparison is already included in payload encode; these are not additive.

| Actual receipt IDs | Key validation | Materialization + per-kind counts | Refinery receipt scan | Warm cache equality | Payload encode | Digest |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 4,119 | 1.03 | 1.02 | 1.09 | 0.29 | 6.84 | 0.72 |
| 60,119 | 14.88 | 11.35 | 15.72 | 5.23 | 39.82 | 11.51 |

The receipt JSON was reused in all six measured moves. At the heavy size the exact cache comparison was roughly 5 ms; reducing only the per-kind tally would target roughly 11 ms across both restores in this fixture, not the full earlier pause. The measured scans are not all of validation; encoding still does other work even with cached receipts. On the three heavy runs payload encode varied substantially, so compare paired controls and break out assembly and non-receipt serialization before claiming an optimization. Do not remove verification, change checksum identity or risk optimistic saves for this timing result. This is not a physical phone measurement, and no protected production code or PR changed.

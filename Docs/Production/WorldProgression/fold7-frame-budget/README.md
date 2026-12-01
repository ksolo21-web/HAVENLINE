# World 1 Fold7: offline frametime grading

This checks a **timing CSV only**. No Fold7 capture was taken or passed. It is not a device tool, test build, profiler, fallback selector or release gate. The pinned [World 1 Fold7 acceptance specification](https://github.com/ksolo21-web/HAVENLINE/blob/7a0f652c0e97229f71c8395ed9a401d083df94d5/Docs/Design/L1-10-level-spec.md) requires no frame over 50.000 ms after control begins; the share above 16.6667 ms is reported separately. Values exactly equal to either threshold are not over it.

Normalize the real per-frame export to `frame,time_from_control_ms,frame_ms`, where frame 0 is the beginning of the first complete measured interval after the first controllable instant, timestamps are **interval ends** relative to the capture's agreed control marker, and each line records one interval in ms. Keep the raw file alongside the normalized version and document the clock and normalization, including any initial partial interval. Do not thin stalled frames, remove dropped presentation intervals, derive timing from an encoded video frame rate or fill gaps. The check rejects wrong field counts, nonpositive/nonfinite values, missing or repeated indices and timestamp/duration mismatches beyond 0.002 ms (independent microsecond rounding). Sequence checks do not prove an exporter did not drop or renumber frames.

```sh
python3 frame_budget.py path/to/normalized.csv
python3 -m unittest -v test_frame_budget
```

Exit 0 means the hard timing cap passed for that CSV; 1 means it failed; 2 means invalid or unreadable input. Review still needs the signed build and runtime/data/fixture identities, Fold7 model, native 1080×2520 footage from first control, complete original trace and hashes, proof of the actual 10 wolves/6 survivors for the stress lane, progression, no spend/ad prompts and pad evidence where applicable. Record 30 FPS fallback separately rather than labeling it a 60 FPS pass. Synthetic tests here check math and rejection paths only.

Seven unit tests pass. No Android device, credentials, signing, PR or gameplay files touched.

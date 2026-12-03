# Software-GL opening sample validation

Against [PR #138 e389b353](https://github.com/ksolo21-web/HAVENLINE/blob/e389b353f04d777f6c0f3bcd2bb9c1aa41749d03/tools/havenline/perf/run_level_profiles.py#L192-L235), run `python3 -B verify.py /path/to/pinned-checkout/tools/havenline/perf`. Eight synthetic fixture checks passed. The replayer accepts 1, 59, 60 or 61 frames for an opening sample. Zero, a negative count and a boolean are rejected. A single-frame replay can then clear a fixture budget. The shipping benchmark code requests 60 opening frames; paid-camp replay checks 16 exactly. This does not show any existing hosted report was shortened, and it is not Fold7 performance evidence.

Candidate follow-up: have the runner enforce the sample size declared by that scenario and runner version. Preserve genuinely historical measurements with explicit provenance; treat incompatible durations as diagnostic, not comparable. Keep the existing caps unchanged. No workflow or PR files modified.

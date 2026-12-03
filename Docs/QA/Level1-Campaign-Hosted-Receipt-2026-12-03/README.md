# Level 1 campaign: the shard result is not the full exit receipt

Exact sources: [#132 shard runner](https://github.com/ksolo21-web/HAVENLINE/blob/a8d69f468b7672ad108a5ff9df12b0925efebdab/tools/havenline/level1/run_level1_suites.py), [#132 workflow](https://github.com/ksolo21-web/HAVENLINE/blob/a8d69f468b7672ad108a5ff9df12b0925efebdab/.github/workflows/havenline-level1-suites.yml) and [#126 completion driver](https://github.com/ksolo21-web/HAVENLINE/blob/3ab84c28a9d16a582db6744dade045d969a0faaf/HavenlineLevel1/tests/qa_level1_completion.py).

The #132 workflow invokes the shard runner, which discovers GDScript suites. Its known completion group launches the 16 historical phases and one separately staged campaign-exit check, not the ten-phase normal campaign sequence. It does not compare durable save payloads across the failed-write/retry pairs. The #126 dedicated driver does both. Simply listing more phases in the shard runner does not inherit its receipt/hash assertions.

An 8/8 assertion unit test imported the exact stock Python modules and replaced process outcomes in memory (no game runs). A benign engine banner and successful exit for every phase produced PASS in the unquarantined shard group even though none emitted a completion receipt. The dedicated driver rejected the empty/banner-only, duplicate-receipt, warning and explicit-failure cases; it accepted one clean receipt. This does not cast doubt on earlier verified real logs or show that a current game assertion is falsely passing.

Before lifting the temporary quarantine, separately capture the dedicated driver's exact-source, two-profile, 26-launch run with all four identical-before/after rollback digests and a fresh-process L2 reopen. A dashboard showing green or a staged `campaign-exit` result is not a substitute. No workflow, production code or PR was changed.

To rerun only this component probe, copy the exact two sources above as `tools/havenline/level1/runner.py` and `completion.py` in a scratch directory, save `probe.py` at that directory's root and run `PYTHONPATH=tools/havenline/level1 python3 probe.py`.

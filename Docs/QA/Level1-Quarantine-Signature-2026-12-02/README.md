# Level 1 CI: exact expected-failure review witness

Read-only review of [PR #131](https://github.com/ksolo21-web/HAVENLINE/pull/131), runner `94c9e3ca3082f1d1cc1000efbbb219c5d64a8dc7`. No workflow, manifest, branch protection, game or pull request was changed.

A legacy quarantine should apply only when its expected structured assertion, exit code, raw outcome, and complete recognized engine diagnostic list still match. The runner in #131 currently skips all nonpasses under an expected-failure record. A documented reason alone is not checked against the actual outcome.

Run `python prove.py /path/to/pinned/tools/havenline/level1/run_level1_suites.py`. The witness calls the real process runner and JUnit writer using controlled stand-ins for Godot; it does not exercise the gameplay suites or hosted Actions. One exact known assertion is skipped. A different assertion, timeout, engine parse error, additional script error after the known assertion, different exit code, missing structured report and unexpected pass all remain visible to the gate. Missing expected-signature metadata is rejected as well. JUnit correctly records 8 test cases, 7 failures and 1 skip.

Do not replace the 59 historical quarantine reasons with guessed signatures. First use the supported launchers for tests that need arguments or their own clocks: the real-time audio check and the multi-process Level 1 completion driver. Then record only genuine reproducible assertion signatures on the selected integration head. Timeouts and unexpected engine diagnostics should not be accepted as coverage. This is a proposed policy with a local test, not release approval or a completed full suite.

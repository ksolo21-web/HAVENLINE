# T11 placement CI: non-fatal script diagnostics

Run `python3 verify.py /path/to/pinned-checkout/.github/workflows/havenline-t11-placement.yml` with Godot 4.7.2. Target [PR #117 at 2d0dc493](https://github.com/ksolo21-web/HAVENLINE/blob/2d0dc4932bfaf3694cb1fc43d467539c094297b3/.github/workflows/havenline-t11-placement.yml#L42-L62). The probe extracts the test loop from the workflow and sends it to Bash in each disposable fixture. Real Godot processes emit the diagnostics; they do not load the game.

| Fixture | Current loop | Candidate loop |
| --- | --- | --- |
| Clean, exit 0 | pass | pass |
| Nonzero engine exit | fail | fail |
| Godot SCRIPT ERROR, engine exits 0 | pass | fail |

Six assertions, 30 Godot launches. The candidate treats SCRIPT ERROR and Parse Error as failures even if exit is zero; this narrow guard does not add approval for known general engine diagnostics. The [hosted job](https://github.com/ksolo21-web/HAVENLINE/actions/runs/46539412971/job/142273859642) printed five passes, not the contents of each suite log; this test does not claim the hosted artifact contained a script error. Review those raw logs before proposing the guard, and consider validating each suite's expected result record independently. No workflow, game code or PR changes.

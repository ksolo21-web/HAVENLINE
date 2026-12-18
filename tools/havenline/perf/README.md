# Profiling a Havenline campaign level

Run from the repository root on Linux with Python 3, Godot 4.7.2 stable, Xvfb, xauth and Mesa llvmpipe. The project must be imported before registry discovery or measurement.

```sh
python3 HavenlineLevel1/tools/hydrate_assets.py
godot --headless --audio-driver Dummy --path HavenlineLevel1 --editor --import --quit
python3 -m unittest discover -s tools/havenline/perf -p 'test_*.py'
python3 tools/havenline/perf/run_level_profiles.py --list-levels
python3 tools/havenline/perf/run_level_profiles.py --repeats 3 --output perf-results
```

For a single cell, add `--ordinal 1 --preset Low --screen cover`. The report includes the minimum, median and maximum over the fresh launches. Within each launch the script records the peak engine monitor readings and the distribution of elapsed time across 60 rendered frames, after 12 warm-up frames. In a 60-frame sample both the nearest-rank p99 and the maximum use the slowest frame. Times are in milliseconds and memory in bytes. The runner creates a marked disposable ledger and private home for each launch. Each registered level after Level 1 requires a matching earned `tests/fixtures/w1_lNN_start_v18.json`. A missing fixture or unavailable renderer fails the run.

The opening route uses the normal thumbstick input, strikes a live tree and rock, carries a unit into an open receiver and checks the ledger debit. The camera follows the route and changes zoom. The report names the counter, conveyors and raid phases available at the loaded start. Level 1 starts with the counter and conveyors locked and its raid disabled. The probe stages the actor at the activity sites to fit the representative workload into a reproducible sample. The route uses seed `113000 + ordinal`. The cover and inner panels use the dimensions documented in [the independent Fold review](../../../Docs/QA/Field-Actions-2026-11-26/Verification/Independent-popup-review.md).

Level 1 also has an operating-camp profile. Run it with `--ordinal 1 --scenario paid-camp`. It loads the repository’s original v17 paid-camp ledger, exercises the shipping migration and samples a 16-frame service and conveyor sequence. Both revisions start at the counter, move to the unload mat on frame 5, visit a fixed viewpoint beside the saw feed on frames 7–9, and return to the mat on frame 10. The viewpoint follows the lane geometry, never the shipment. Two draws at increasing progress must show the same debited load. Its receipts track a new shelf debit and moving cargo, the live customer queue, completed service, and a camera pan and zoom. Every preset and panel runs both scenarios. Higher registered levels use their own start fixtures. Use `--list-cases` for the complete scenario matrix.

## Reading the budget

`perf_budget.json` stores a row for each ordinal, scenario, preset and panel. The first three measurements determine the absolute ceilings. Counts and bytes get 30% above the observed peak and process/physics times get 50%. A reading above 80% of its limit warns, and a reading over the limit fails. For an updated branch the workflow measures the base with the same probe on the same worker. Each wall percentile uses the base's median of three launches and a 50% relative allowance. A wall comparison from an incompatible machine is reported as uncalibrated unless a matched reference is provided. The GitHub Actions artifacts contain the per-run measurements and Markdown table.

To calibrate new coverage, run with `--measure --repeats 3` and write the report to a separate directory. Use `--from-report PATH` for each disjoint shard and `--measure --write-budget NEW_FILE` to derive an initial file. Keep an existing cell's budget when investigating a regression. For offline comparison, `--from-report PATH --budget FILE` uses the captured measurements without launching Godot. Supplying `--wall-reference PATH` compares wall times against a previous same-worker run.

The device target is the Samsung Galaxy Z Fold7. These are software-GL counters and process timings. Testing the 16.67 ms frame target and 50 ms cap requires a frame-time trace on the physical device.

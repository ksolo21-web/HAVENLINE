# T11 placement: proposed merge verification

2026-12-03 UTC. PR #117 proposed merge `5b05f3c58eff08c098fa0849c4b7849f1d84fb24`, project tree `82afbc7218009de0909d50aee97e09cb99bc2`. Godot 4.7.2 stable official ed1daf0bf. Fresh import; distinct XDG directories per suite; headless, fixed 60 fps, Dummy audio. No source changes. Ran the five suites from the branch's placement CI workflow.

| Suite | Passed | Failed |
| --- | ---: | ---: |
| Basic placement | 29 | 0 |
| Camp raid | 53 | 0 |
| Camp controls | 20 | 0 |
| Run input | 21 | 1 |
| Camp gate routes | 22 | 0 |
| Total | 145 | 1 |

Camp Move preserved one paid cooker (12 wood, 8 stone) at (4.5, 2.75) in a new process and prevented the same-frame stale Map tap. Failed motion assertion: both boots settle above the snow at multiple release phases. Merge minimum sole Y on turn/brake: -0.005629 m, with assertion requiring above -0.0025 m and clear stops. Same local engine and invocation on PR head `2d0dc4932bfaf3694cb1fc43d467539c094297b3`: 22/22, minimum -0.000714 m. One paired result: do not attribute the difference to either changed file without repeated runs. No on-device, TalkBack, visual acceptance, or review clearance implied.

Reproduce from an isolated exact checkout: import with `godot --headless --audio-driver Dummy --path HavenlineLevel1 --editor --import --quit`; use fresh XDG config/data/cache per run and `godot --headless --fixed-fps 60 --audio-driver Dummy --path HavenlineLevel1 --script res://tests/qa_field_run_input.gd`. For fresh review, repeat the two revisions without changing this script or threshold.

## Paired repeats, 2026-12-04 UTC

Alternated merge/head/merge/head on the same local installation. Each run used a new XDG profile, the unchanged test, fixed 60 fps and Godot 4.7.2. All four returned exit 0 and 22/22; minimum sole readings in run order: -0.760, -0.864, -0.703, -0.782 mm. The unchanged 2.5 mm limit passed in every repeat. Combined with the original pair: merge 2/3, head 3/3. An intermittent miss was observed once; these repeats do not establish a deterministic merge regression or erase the initial miss. No gameplay changes or formal approval.

## Regressions specific to the newer base

On the same exact merge and engine, ran the two unmodified regression scripts at `Playtests/T10-Feedback/Playground-0.10.8/tests/` against `HavenlineLevel1`, in separate marked disposable profiles and isolated XDG directories. The map legend passed 14/14 assertions, including closed-map no-reflow, first-open 56 px legend in the 54±4 px band, and re-open. Save publish passed 15/15: this process's own rename/hash interval was not mistaken for another writer, a real second writer still detected, carry continued, and the latest state reached the journal. Both scripts returned exit 0. The save script emitted one Godot resource still in use at exit, so this is an assertion pass, not a diagnostic-clean run. No files in the product tree or PR were changed.

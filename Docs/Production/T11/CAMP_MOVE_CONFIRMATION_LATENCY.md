# T11 Camp Move candidate: confirmation latency

Measured against candidate `0c1a46643d5618d0bb2fc8774cddbc18b24b6c1e`. All 32 moves remained durable, rechecking the journal hash and unchanged purchase ledger before the input call returned. That synchronous wait is not suitable as the final fix: input is blocked for over 50 ms in all runs at 20k and 60k receipts. Keep this version out of PR #117.

| Gather/purchase receipts in save | Median | Worst | Over 16.67 ms | Over 50 ms |
| ---: | ---: | ---: | ---: | ---: |
| 119 | 10.269 ms | 12.424 ms | 0/8 | 0/8 |
| 5,119 | 39.873 ms | 44.219 ms | 8/8 | 0/8 |
| 20,119 | 119.650 ms | 130.993 ms | 8/8 | 8/8 |
| 60,119 | 210.340 ms | 367.013 ms | 8/8 | 8/8 |

Each cohort was an independent process and disposable camp. A paid cooker was moved through actual map preview and same-pointer release between legal tiles, with field physics active at confirmation. Extra history consists of distinct synthetic gather receipts and matching banked wood, not full campaigns. Time covers input dispatch through return, including synchronous native validation and commit, not total frame time. Linux headless on Godot 4.7.2; not Fold7/device evidence.

**Next design:** keep the old location and route while a move is visibly pending. Use the native background commit, recheck the authorized preview and latest committed layout, and apply the new location only for the success of that exact write. Keep duplicate confirmation idempotent. Rejection must leave the prior layout usable; verify concurrent freight, pause/close, matching committed revision, safe retry and post-success cold reopen. Remeasure main-thread capture separately from background wait, since background writing alone does not guarantee meeting a frame budget.

Reproduce against the pinned candidate with the sibling script. On Linux create a fresh `/tmp/havenline-l1-v3-XXXXXX` directory per cohort and write `HAVENLINE-ALFRED-V3-DISPOSABLE\n` to its `L1-DISPOSABLE` sentinel. Run `godot --headless --fixed-fps 60 --path HavenlineLevel1 --script /absolute/path/native_placement_confirmation_latency.gd -- --l1-disposable-profile="$profile" --t11-place-write --history=20000`. The four inputs are 0, 5000, 20000 and 60000.

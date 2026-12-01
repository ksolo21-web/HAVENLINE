# T11 Camp Move: failed-save baseline

Exact PR #117 head `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, active game tree `98452ed03810338e1c18132a50ea97e09cb99bc2`, Godot `4.7.2.stable.official.ed1daf0bf`. Baseline diagnostic, not a fix or approval.

With a paid cooker and a known earlier position saved, open Camp Move through the real L binding, select the cooker, preview a valid adjacent quarter-grid site, and press and release **Place here** with the same pointer. Field physics is enabled so the write is deferred. With a busy writer in the disposable profile, the camp confirms the move and clears the preview before the journal is written. The pause flush fails: the journal bytes and purchase are unchanged, but the live cooker, input and route revision still reflect the move. A fresh process restores the earlier saved position and operating apron. Once the lock is clear, the move can be retried without a new debit; a third process shows the new position and the original receipt.

Future acceptance: do not confirm a move before a durable write. On write rejection, preserve or restore the previously committed layout, input/output markers and route state. Keep the purchase ledger intact and offer a clear retry path. Test the ordinary deferred-save path, including when freight is moving, not just sync test-mode writes.

## Reproduce

Use the sibling GDScript as an external script with the pinned game tree. This never opens a player profile.

```sh
profile=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$profile/L1-DISPOSABLE"
probe=/absolute/path/native_placement_save_failure.gd
godot --headless --fixed-fps 60 --path HavenlineLevel1 --script "$probe" -- \
  --l1-disposable-profile="$profile" --t11-place-write &&
godot --headless --fixed-fps 60 --path HavenlineLevel1 --script "$probe" -- \
  --l1-disposable-profile="$profile" --t11-place-read --retry &&
godot --headless --fixed-fps 60 --path HavenlineLevel1 --script "$probe" -- \
  --l1-disposable-profile="$profile" --t11-place-read --final
```

Observed: 6/6 on failure, 4/4 on cold read and retry, 1/1 on final cold read.

# T11 native repair: failed-save baseline

PR #117 at `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, game tree `98452ed03810338e1c18132a50ea97e09cb99bc2`, Godot `4.7.2.stable.official.ed1daf0bf`. Diagnostic only. The script seeds a disposable profile and invokes the native repair action, not a gesture replay. It asserts legacy behavior rather than certifying it.

A normal cooker is bought once and destroyed through the raid system. With the required repair stock already committed, a disposable lock representing a busy save writer is held. The active scene returns success and shows the cooker as usable before its save commits. When the save then fails, inventory rolls back and the profile file stays byte-identical, but the scene still shows a usable cooker. A new process correctly opens the cooker as destroyed, with the original materials and one original purchase receipt. The failed action is not charged.

Acceptance for a future replacement (or any native repair integration): do not show success, claim restored availability, or play completion feedback before a durable commit. On failure, the active scene, raid state, and ledger must agree with persisted state. Retest a legitimate retry through cold reopen, with exactly one debit and one replacement receipt; no live save or engine code was changed in this diagnostic.

## Reproduce from the pinned game tree

Run on Linux using the sibling GDScript as an external script against the pinned copy of `HavenlineLevel1`:

```sh
profile=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$profile/L1-DISPOSABLE"
for mode in --write --cold; do
  godot --headless --fixed-fps 60 --path HavenlineLevel1 \
    --script /absolute/path/native_repair_save_failure.gd -- \
    --l1-disposable-profile="$profile" "$mode" || break
done
```

Observed: 8/8 live and 3/3 cold diagnostic checks. The busy-writer marker is only created in the isolated profile.

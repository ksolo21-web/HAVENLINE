# Native T11 recovery baseline (not a fix)

Verified on placement head `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, game tree `98452ed03810338e1c18132a50ea97e09cb99bc2`, Godot 4.7.2. The fixture funds initial construction and injects damage through the native raid system. It exercises the real repair transaction entry on both targets and then reopens the same isolated journal in a fresh process. It is not a full player route or an integrated T11 repurchase test.

9/9 assertions before exit; 2/2 after cold reopen. An underfunded fence repair changes no stock. A funded fence repair costs exactly 8 wood and 3 stone; repeating it has no effect. At zero HP the cooker is unusable. The legacy repair then restores it for 12 wood, 8 stone and 5 metal while preserving only the original build receipt. The cold process sees both targets restored and all 20 wood, 11 stone and 5 metal in the repair journal. That durable legacy outcome is the negative baseline for the intended separate Level 1 repurchase.

Run from the repository root after importing the game as usual, using a new disposable profile:

```sh
set -eu
profile=$(mktemp -d /tmp/havenline-l1-v3-recovery-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
probe="$PWD/Docs/Production/T11/native_recovery_baseline.gd"
for mode in write cold; do
  godot --headless --audio-driver Dummy --fixed-fps 60 --path HavenlineLevel1 \
    --script "$probe" -- "--l1-disposable-profile=$profile" "--$mode"
done
```

The checker is intentionally expected to pass on the old behavior. Keep it as pinned before evidence; the acceptance test for the fixed build must invert the cooker check, verify a distinct durable replacement receipt, and keep the fence case unchanged.

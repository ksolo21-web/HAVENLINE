# T11 Camp Move: late save refusal

Exact PR #117 proposed merge `5b05f3c58eff08c098fa0849c4b7849f1d84fb24` (commit tree `9a1bd7c066c3d0f9a922677b74a108bdd3360006`), Godot 4.7.2 `ed1daf0bf`. No game, workflow or PR changes.

The original placement test stages only prerequisite sites and gathered stock, pays for the cooker through the ordinary movement/tender interaction, and previews a legal move at (4.75, 2.75). This derivative test flushes the existing checkpoint, holds a live-PID marker in the guarded disposable journal lock without modifying the primary, then sends the last touch release. Before polling saves, the UI accepts the move. A synchronous flush surfaces the worker save refusal deterministically as error 44 (ERR_BUSY). It does not simulate real waiting time.

Observed defect: placement and its input remain at the moved location in the same session **after** the save refuses; input remained displaced 9.886 m. The primary digest did not change, no new resources were charged, and a separate process restored the original (0.55, -6.20) site with its original one 12 wood/8 stone receipt. 25 writer checks and one cold check passed as reproduction assertions, **not** as placement acceptance.

Reproduce with the adjacent script against the imported exact project:
```sh
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
iso=$(mktemp -d /tmp/havenline-t11-lock-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
for phase in write read; do
  XDG_DATA_HOME="$iso/data" XDG_CONFIG_HOME="$iso/config" XDG_CACHE_HOME="$iso/cache" \
    godot --headless --fixed-fps 60 --path HavenlineLevel1 --script /absolute/path/probe.gd -- \
      "--l1-disposable-profile=$p" "--t11-place-$phase"
done
```

Review target: the existing deferred-commit candidate must retain the old live position and input on this refusal, leave the receipt intact on cold reopen, and publish exactly one change in the matching no-lock control. This witness does not certify that candidate, ordinary successful-save timing, Android or TalkBack.

# T11 east fence repair: check the opening again on confirmation

Candidate admission helper only. Applies to the two breachable east fence panels and the player's carried stock; does not call the native writer, change collision or repair anything. It rechecks the live damage, carried stock, save revision, actual proximity and the existing native breach-occupancy guard when a confirmation is evaluated. It also refuses during a native save or outbound Carry flight. The helper is not wired into the UI or the survivor's repairs.

On the exact native engine tree `98452ed03810338e1c18132a50ea97e09cb99bc2` (Godot 4.7.2 `ed1daf0bf`), the actual native damage path creates a breach and the exact same valid repair confirmation temporarily becomes unsafe when a wolf occupies that opening. Once the wolf is removed it becomes eligible again. Leaving repair range, presenting an old journal revision, and capturing a wallet or damage different from live state all refuse the confirmation. The scene and on-disk journal remain untouched throughout. Nine checks passed. This is an author-run admission test, not a collision-animation or physical-device review.

**Remaining integration:** the freeze/commit procedure must still recheck the actual state at the accepted write boundary, keep actor ingress from racing between acceptance and collision changes, and wait for the authoritative journal result before presenting success. The helper does not prove the rest of the full checkpoint matches live state or hold actors in place after it returns. Save/flight refusal exists in the helper but is not part of this nine-check run. No protected Forge code, current repair UI, save schema or PR changed.

## Reproduce

Import the staged game with isolated XDG dirs and use a new disposable profile.

```sh
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
godot --headless --path HavenlineLevel1 --fixed-fps 60 \
  --script "$PWD/Docs/Production/T11/fence-repair-admission/probe.gd" \
  -- --t11-place-write --l1-disposable-profile="$p"
```

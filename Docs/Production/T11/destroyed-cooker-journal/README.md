# T11 destroyed cooker: native replacement accounting probe

Evidence only, on engine tree `98452ed03810338e1c18132a50ea97e09cb99bc2` with the staged T11 recovery quote. Godot 4.7.2 `ed1daf0bf`, 60 simulation FPS, separate writer and cold reopen. 13 + 2 assertions passed. No shipping repair/button/price, Forge files or save schema changed.

A native raid disables a paid Tier 1 cooker. Its original purchase cost was 12 wood and 8 stone. The current zero-HP repair would also charge 5 metal. This probe tests a detached save projection, with the new amount placed in **the existing repair-spend field for feasibility only**. The existing native journal stores both the debit and the restored health atomically: 14 wood/10 stone go to 2 wood/2 stone. A competing lock leaves the old file, disabled cooker and wallet unchanged; a fresh process restores health, exact balances and only the original build receipt.

Do not ship the projection as a replacement purchase. A duplicate native offer receipt is refused, a new unregistered ledger fails inventory conservation, and the native raid serializer does not round-trip a replacement marker. The save can prove that stock was spent, but it cannot distinguish the projected replacement from a repair or identify a distinct replacement for the destroyed site. A durable replacement receipt and per-wreck identity belong in the authoritative save contract, with coverage for a second wreck, stale confirmation, restart and interrupted commit. No further gate is opened by this test.

## Reproduce

With the branch's Godot project imported and isolated XDG config/data/cache, create a new disposable profile and run both phases against it. Do not point at a player's profile.

```sh
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
for phase in write read; do
  godot --headless --path HavenlineLevel1 --fixed-fps 60 \
    --script "$PWD/Docs/Production/T11/destroyed-cooker-journal/probe.gd" \
    -- --t11-place-$phase --l1-disposable-profile="$p" || exit $?
done
```

# World 1 FV1: native raid can launch before tower purchase

This turns the known FV1 design/source difference into a reproducible native gameplay test. Source: PR #117 engine tree `98452ed03810338e1c18132a50ea97e09cb99bc2`; Godot 4.7.2 `ed1daf0bf`. Design: [pinned World 1 draft at 7a0f652c](https://github.com/ksolo21-web/HAVENLINE/blob/7a0f652c0e97229f71c8395ed9a401d083df94d5/Docs/Design/L1-10-level-spec.md), FV1/H3/V4: no raid until the tower is built, first warning 1200 active simulation seconds after completion. The test does not change the design or patch Forge's runtime.

The disposable camp uses native prerequisite payments. With the tower still locked before east expansion, advancing 1200 simulated seconds leaves the first countdown untouched. After the paid east expansion opens an offer for the tower, the test leaves that offer unpaid and uses a valid unattended position. The current native wave controller counts to a 300-second warning, then creates three real raid wolf nodes at the east gate, still at Level 1 without a paid tower. Seven checks confirm the fixture and the observed baseline. It calls the native raid controller at selected simulation-time boundaries rather than spending 25 wall-clock minutes or invoking the entire frame loop for that period.

Cause: the wave adapter arms when the watchtower offer is open **or** when the tower is complete. This is separate from the quiet-gap and level-transition changes. Suggested Forge regression shape: keep the locked and open-but-unpaid scenes both quiet after 1200 seconds; then pay the tower and verify a fresh 1200 seconds before warning, its full 300-second warning without damage, and owned vs offered distinction over cold reopen. Resolve saved warnings from the prior engine through the migration policy, not by silently rewriting native test expectations or existing player saves. No changes to either PR, game, data or prices.

## Reproduce

Import the exact test engine, set isolated XDG directories, and create a new disposable profile instead of using any player save.

```sh
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
godot --headless --path HavenlineLevel1 --fixed-fps 60 \
  --script "$PWD/Docs/Production/WorldProgression/world1-unbought-tower-raid/probe.gd" \
  -- --t11-place-write --l1-disposable-profile="$p"
```

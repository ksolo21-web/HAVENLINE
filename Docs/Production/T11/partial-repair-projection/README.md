# T11 partial cooker repair: detached journal candidate

**Scope:** a paid Tier 1 cooker at partial health. Does not bind an action to a button, change the current game, or replace the live raid repair path. Does not implement destroyed-equipment replacement, other equipment, furnace recovery, or release approval. Neither engine PR nor protected Forge files changed.

This candidate prepares a detached copy of the existing native save. A free repair clears light damage without adding spending. A priced repair reduces carried stock and appends the exact same amounts to the existing native repair totals. It does not add a second ledger or change the save schema. The confirmation includes the actual native journal revision and is rejected if the version or health changed. The caller must supply a coherent current checkpoint, be at the authorized site, and write through the native single-writer path before exposing any live result.

The test stages a normally owned cooker, damages it through the native raid method, and verifies against the reconciled T11 pricing rule. At 26/28 HP the cost is empty (no tier loss); at 14/28 HP the existing paid Tier 1 price produces 3 wood and 2 stone. This is a prototype using the actual paid Tier 1 price, not a newly invented live offer. It independently exercises both sides of native conservation (no debit without spend, and no spend without debit); a competing journal lock leaves the old file, condition, and wallet unchanged. A second attempt commits the detached copy, and a separate real field process restores the cooker and exact balances, with the original build receipt still present once.

Expected count: 16+2 free and 19+2 paid. Tested using Godot 4.7.2 `ed1daf0bf` against engine tree `98452ed03810338e1c18132a50ea97e09cb99bc2` and the exact existing staged T11 quote. These are author-run tests. The native game's existing repair code still behaves as before. The next integration needs an isolated authoritative save/acknowledgment from the actual repair control before any UI or layout changes, and an independent critic.

## Reproduce

Import this branch's HavenlineLevel1 project, set isolated XDG cache, data and config folders, and create a fresh /tmp/havenline-l1-v3-XXXXXX directory for each mode. Each requires a regular L1-DISPOSABLE file containing HAVENLINE-ALFRED-V3-DISPOSABLE and a final newline. Use each mode's same disposable profile in its two new Godot processes:

```sh
for phase in write read; do
  godot --headless --path HavenlineLevel1 --fixed-fps 60 \
    --script "$PWD/Docs/Production/T11/partial-repair-projection/probe.gd" \
    -- --t11-place-$phase --l1-disposable-profile="$PROFILE" --$MODE || exit $?
done
```

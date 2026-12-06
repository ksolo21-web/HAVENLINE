# Lane B → A/C: preserve returning owl state at the Level 30 chest

**Status: integration request only.** Do not activate a grant, revive a fallen owl, remove an existing owl, or change original fees or raid timing based on this note.

## Native baseline and design source

On direct target `d010cdb38d2d6857e9851cff9746bba1d5c68f1c`, a disposable earned L11 profile used the current roost to buy an owl with six meat. After a cold boot it had one visible owl at 12 HP, no replacement payment and no repurchase offer (15 checks including initial purchase). In a second copy, native contact defeated that owl and a scripted roost visit paid two replacement meat. Cold boot retained the original six recorded, two paid/four due for replacement, zero completed replacements, 0 HP and no active owl (13 checks). A synthetic contact enemy was removed before publishing that test journal; no live encounter or L30 claim was tested. The [existing owl contract](https://github.com/ksolo21-web/HAVENLINE/blob/d010cdb38d2d6857e9851cff9746bba1d5c68f1c/HavenlineLevel1/tests/qa_owl_contract.gd) separately covers the grandfathered route in its isolated harness.

The approved `rewards_chapters.json` (SHA-256 `83d035bf3581522abc495dd26e98625044c23e1f442a9f6cf09cd1ecf7973b48`) gives the owl on the Level 30 chapter chest, earned by verified level completion independently of optional Siege Night. The B eligibility fixture is not a migration or warning implementation: it consumes a mocked chest claim and equipped species, has no actor-life state, and leaves runtime admission off. Current owl ownership comes from the old funded roost or a grandfathered entitlement; effective activity also requires positive HP.

## Requested ownership and boundaries

- **A**: map native owl entitlement, HP, active/equipped state and partial replacement receipts into an agreed typed returning-save projection. Do not infer a chest claim from a roost or vice versa. Keep a single species identity and preserve the old slot and paid replacement credit. Submit legacy and current-format migration checks without rewriting historical paid prices.
- **C**: handle the first authoritative L30 claim and exact retry. If the same owl is already owned, the chest must still settle every other authored reward once without duplicating or trading the pet. Keep revival/grant interactions disabled until the treatment of a fallen owl with paid replacement progress is explicitly resolved. Not granting a second bird is not a reason to withhold the rest of the chest.
- **B**: consume the reviewed equipped/active and alive result and the pinned ticket's approved cue times. Do not treat a chest receipt, an unequipped bird, or a fallen actor as an early-warning source. Do not move the ordinary warning, side reveal, or attack schedule. The base warning is 300 seconds and the base side reveal T−60; a reviewed ticket must specify which cue the owl advances by 15 seconds. The current owl also affects camp attendance when the player is far away, so test against the same pinned raid/times, not a fresh attendance-sensitive launch each run.

## Acceptance before integration

1. Test fresh L30 (no owl), an active funded-roost owl, a grandfathered owl, and a fallen owl with two paid/four due. First claim, timeout/retry and cold reopen must retain one identity and exactly one grant of other eligible rewards. Test explicit preservation of original receipts and avoid silently resetting partial meat.
2. Use the same pinned raid for active/alive, fallen and unequipped cases. Show only the reviewed advanced cue when eligible; normal warning, reveal, attacks and occupied sides remain identical. Retry the cue across save/reopen and an equip toggle without duplicates. No UI meaning may rely solely on color, sound or vibration.
3. Repeat with a player who lost or skipped Siege Night and with no pet equipped. No pet, optional win, or purchase is required to complete World 1.

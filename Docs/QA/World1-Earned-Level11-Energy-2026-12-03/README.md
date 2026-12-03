# Earned Level 11: resource interaction check

**Result:** 17/17 write and 6/6 cold-reopen checks passed using the exact Godot 4.7.2 [#142 integration merge](https://github.com/ksolo21-web/HAVENLINE/commit/2bd2f5eff37d2971fa5fa4f118c54b29ce9ecd78) and an untouched copy of the [earned Level 11 checkpoint](https://github.com/ksolo21-web/HAVENLINE/tree/259934139ce59e580c13b6cc17cf18129a58c6e8/Docs/QA/World1-Earned-Level11-Checkpoint-2026-12-03). Original checkout and original save were unchanged. The test needs neither a vehicle nor seeded resource balances.

- Used the live oil donor, contextual pry contact, native pickups and storehouse parcel landing. At the nearest coal bank in the inspected seed region (world1/3/1/coal/0, 130.06 m from the world origin), dispatched three already-verified mining contacts through the live resource depletion method. Result: nine coal banked and one crude converted to one fuel with one refinery receipt. A fresh process read those exact balances.
- This test **places the player at each interaction site**; it does not prove a continuous walking route, navigation, coal swing animation, or balance. The tested tree has no smokehouse purchase, so no first payment or completed Level 11 was verified. The first draft stage needs one coal and one fuel; the whole level needs 21 coal and 17 fuel. Next: prove accessible walking legs from the earned camp through oil and coal and back, then pay the actual first plot on a candidate that includes it. The energy totals here do not satisfy the full level.

## Reproduce

Download the sibling QA GDScript, and decompress the earned checkpoint's envelope into a new marked disposable profile. Run from an exact, hydrated/imported project with `GODOT_PROJECT` pointing to HavenlineLevel1 and `SCRIPT` pointing to the downloaded script. Do not use a player profile.

```sh
profile="$(mktemp -d /tmp/havenline-l1-v3-l11-energy-XXXXXX)"
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
gzip -dc field-inventory-v1.json.gz > "$profile/field-inventory-v1.json"
export HOME="$profile" XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
godot --headless --fixed-fps 60 --audio-driver Dummy --path "$GODOT_PROJECT" --script "$SCRIPT" -- --l1-disposable-profile="$profile"
godot --headless --fixed-fps 60 --audio-driver Dummy --path "$GODOT_PROJECT" --script "$SCRIPT" -- --l1-disposable-profile="$profile" --energy-cold
```

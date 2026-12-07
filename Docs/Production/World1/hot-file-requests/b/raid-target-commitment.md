# Raid target commitment: native baseline for World 1

This is a test-only handoff. It does not alter enemy AI, damage, camp costs or runtime registration.

The [native raid dispatcher](https://github.com/ksolo21-web/HAVENLINE/blob/d010cdb38d2d6857e9851cff9746bba1d5c68f1c/HavenlineLevel1/field_raid_wave.gd#L158-L201) holds an existing target through a committed windup. The contact check is separate: a now-invalid target is missed rather than turning a pending hit on the hero into a hit on a gate. The next fresh decision may choose the gate.

[Standalone fixture](../../../../../HavenlineLevel1/tests/w1/b/qa_raid_committed_target.gd), exact active baseline `d010cdb38d2d6857e9851cff9746bba1d5c68f1c`, Godot 4.7.2:
- East and south gate checks each passed 10/10. A synthetic raider selects an exposed hero. The fixture puts the hero inside camp during the committed windup. Contact is refused, both HP pools remain unchanged, and only a fresh gate target causes the recorded gate damage.
- The isolated control that removed only target commitment failed four checks: the stale hit was redirected to the gate and gate HP fell twice. No production combat code was changed.
- These are native target-selection and contact calls at controlled scene positions. The fixture does not play locomotion, animate a full attack, establish frame timing, adjudicate survivors or pets, or verify a full raid. Preserve this invariant when wiring late-world enemy selection and independently verify any attack clip and interruption on an approved exact build.

Run independently on fresh marked profiles in an imported project, separately for east (default) and south (add `--south-gate`):

```bash
scratch=$(mktemp -d)
export XDG_DATA_HOME="$scratch/data" XDG_CONFIG_HOME="$scratch/config" XDG_CACHE_HOME="$scratch/cache"
profile=$(mktemp -d /tmp/havenline-l1-v3-raid-target-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
godot --headless --path HavenlineLevel1 --script res://tests/w1/b/qa_raid_committed_target.gd -- "--l1-disposable-profile=$profile"
```

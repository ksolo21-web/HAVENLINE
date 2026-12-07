# Camp Move: release and interruption ownership

Status: local desktop witness, handoff only. No runtime changes in this commit.

- Active World 1 base: `d010cdb38d2d6857e9851cff9746bba1d5c68f1c`. Held comparison: [PR #117](https://github.com/ksolo21-web/HAVENLINE/pull/117) at `2d0dc4932bfaf3694cb1fc43d467539c094297b3`. Do not merge or wholesale cherry-pick the older branch; this base adds its own input owners.
- Current-build [placement logic](https://github.com/ksolo21-web/HAVENLINE/blob/d010cdb38d2d6857e9851cff9746bba1d5c68f1c/HavenlineLevel1/field_camp_layout.gd#L590-L649) moved an owned cooker on pointer-down. Four setup checks passed and the hold-to-place negative failed as expected. The fixture opens Camp Move via the real dock, selects the cooker by its displayed model, and tests a verified legal preview. That cooker was paid by a disposable fixture only; no price or purchase logic changed.
- With a local touch-only candidate, pointer-down arms Place without moving it, only a matching pointer-up inside the still-enabled button commits, and cancel or outside release disarms. Candidate blob `85520f406aeead8ab2b256608912ed5d4fe4e8fb`; Godot 4.7.2 locally passed 13 live and 3 cold assertions. This includes other-pointer release, cancellation, outside release, one move, the original 12 wood/8 stone receipt remaining unchanged, Map reopening after Camp Move closes, and the restored cooker position.
- **Do not ship this candidate by itself.** In the same desktop fixture, sending the app pause notification between pointer-down and pointer-up left the candidate armed, and a stale release moved the cooker. [Shared cancellation](https://github.com/ksolo21-web/HAVENLINE/blob/d010cdb38d2d6857e9851cff9746bba1d5c68f1c/HavenlineLevel1/field_opening.gd#L391-L415) clears movement, Map, dock, vehicle and raid pointers, not the Camp Move pointer. A's shared input/lifecycle owner should clear the layout gesture on pause, focus loss, viewport/fold transition and transfer of modal ownership. Preserve the exact original journal and unrelated controls. An isolated test that called only the existing layout cancellation helper immediately after the pause passed all six checks and kept the cooker in place. This confirms the missing handoff in this fixture, not an integrated fix. The platform's ability to deliver a stale touch after actual background/fold was not tested.
- Camp Move checks must include Map, Tutorial and Accessibility, truck, dock and raid input in the same frame. The after-close Map control is not proof of modal priority. Confirm keyboard/mouse parity, no preview or ledger mutation on cancellation, successful fresh intentional input, and real Fold7/Flip7 acceptance. Keep the new integration gated by A/D review and exact-head CI; don't change the old branch, shared registrations or live gameplay from this handoff.

## Same-frame Map ownership, verified separately

In the unmodified active-base runtime, the real Camp dock opens Camp Move, then two separate fresh-process cases open Map on top in the same frame: releasing a finger that had captured Map before opening Camp Move, and tapping the old Map hitbox with a new finger after opening Camp Move. Setup checks confirmed Camp Move really was open before the event. The modal-exclusion assertion failed in both cases. The local release-to-place change alone had the same result.

An isolated control called the existing shared gesture release immediately at the handoff: it stopped the held-finger case, but a fresh tap at the still-live Map hitbox could still open Map. Adding a fixture-only suppression of that hitbox made both cases pass (6 held + 5 fresh assertions). This is evidence that clearing old captures and suppressing new Map input are separate requirements. It is not a production patch. The normal reopen-after-close control remains covered by the earlier candidate test.

Recommended scoped integration: when Camp Move takes ownership, clear the previous Map capture, block the active modal from opening through another input handler, and preserve fresh Map input (including keyboard and assistive activation) when Camp Move closes. Do not replace the active input dispatcher: it also routes tutorial and Accessibility controls. No change to gameplay, button layout, price, save authority, or CI is proposed by this evidence update.

## Narrow local port and old-save proof

A three-file local rehearsal keeps the active branch's North-wall migration and newer Tutorial and Accessibility dispatch. The port applies the modal priority only while Camp Move is active and retains Map's keyboard focus exception outside it. This is not an authorization to edit A's shared dispatcher or publish the port.

The scratch port passed 49 headless Godot 4.7.2 checks on the exact active base: keyboard 13; held and fresh Map input 6 + 5; simulated pause 6; touch 16; and separate-process cooker recovery 3. Touch cancellation clears the preview, so a deliberate new preview is required before Place can commit. Keyboard Enter cannot steal an active touch placement. The cooker moves and saves at (4.75, 2.75) with its original single receipt. These checks do not cover physical touch/fold, TalkBack, renderer performance, or hosted CI.

The [standalone North-wall save fixture](../../../../../HavenlineLevel1/tests/w1/d/qa_north_wall_cold.gd) adds a distinct cold-boot check. The native journal writer stored the paid synthetic counter at the previous (4.0, −9.0) coordinate and read it back unchanged (5 setup checks). The same journal cold-booted on active World 1 and on the narrow port (4 checks each): the bay and guard moved to (4.0, −9.3) without a duplicate paid receipt or progress lock. A negative control that removed only the two migration lines still loaded the receipt, but locked progress with “Saved camp layout could not be restored.” Do not drop that migration when integrating the placement change. This does not establish that the older PR was broken on its own baseline.

Run the fixture outside normal gameplay with a fresh marked disposable profile, then a new process using its exact journal. The script refuses a pre-existing primary or backup for seed and checks the cold primary still contains the exact old coordinate before starting the game.

```bash
sandbox=$(mktemp -d)
export XDG_DATA_HOME="$sandbox/data" XDG_CONFIG_HOME="$sandbox/config" XDG_CACHE_HOME="$sandbox/cache"
profile=$(mktemp -d /tmp/havenline-l1-v3-north-wall-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
godot --headless --path HavenlineLevel1 --script res://tests/w1/d/qa_north_wall_cold.gd -- "--l1-disposable-profile=$profile" --north-migration-seed
godot --headless --path HavenlineLevel1 --script res://tests/w1/d/qa_north_wall_cold.gd -- "--l1-disposable-profile=$profile" --layout-cold
```

A and D should review the three-file scope together before any integration; Forge and Warden still own their normal review and exact candidate gates.

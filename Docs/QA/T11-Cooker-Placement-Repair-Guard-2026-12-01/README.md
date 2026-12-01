# T11: Candidate guard against moving a cooker beyond repair reach at the fence

This proposed patch touches only `HavenlineLevel1/field_camp_layout.gd` on the exact PR #117 game tree `98452ed03810338e1c18132a50ea97e09cb99bc2` (`2d0dc4932bfaf3694cb1fc43d467539c094297b3`). It is stored as a patch for review; it is not in the engine PR or the active build. No protected raid, survivor, save, art, or economy files changed.

The blocker was verified in [the native boundary witness](https://github.com/ksolo21-web/HAVENLINE/commit/d6261e04067e3d57c6394fd955231902d4c5e837). The candidate projects the existing repair point by the same delta as the proposed move, then rejects an outside repair point before the move is committed. The preview provides an accessible, specific reason. Legacy restore validation deliberately skips this new admission rule: older camps still load exactly where saved, and a player can move a cooker inward without a second payment.

## Reproduce
Import the unmodified baseline and a disposable copy with `candidate.patch` applied; use Godot 4.7.2. Run `bash run.sh /path/to/baseline/HavenlineLevel1 /path/to/candidate/HavenlineLevel1 /path/to/prior-boundary/probe.gd`. The last file is the linked boundary witness's probe, used to generate a real legacy journal with an outside repair point. This probe covers normal keyboard/touch preview, direct move admission, an unchanged journal for rejected moves, and successful inside placement on a separate cold launch. `focused.log` separately runs the unmodified placement suite on the candidate.

This is a prevention guard for the demonstrated outside-camp geometry only. It does not fix the old repair pad/marker lingering during a move, guarantee that every inside point is pathable, or automatically move legacy machinery. A complete repair still needs the source owners to refresh both visual locations and revalidate a survivor's existing job and exact stock.

## Result

18/18 candidate boundary checks and 29/29 original focused checks. The baseline seeding run passed its 10 controls. All 30 edge positions that passed old geometry in each candidate profile were refused for new moves; the saved edge position opened unchanged. The replacement inside position was saved and restored without another purchase in both profiles.

# Havenline team briefing: Midnight Man

Read [the motion pilot](MOTION_PILOT.md), [the approved character design](README.md) and [the Raz benchmark at about 0:40](https://x.com/NickDevFE/status/2095497040205631919) before an assignment touching this character. Apply this briefing to the Midnight Man motion pilot only; it does not assign work, change Codex-owned branches or affect T11.

The [roster-wide humanoid motion standard](../HUMANOID_MOTION_STANDARD.md) also applies to this pilot and guides separate assignments for every other playable lead and survivor. The cases below are the Midnight Man-specific calibration.

**Rule everyone must know:** prove the motion before adding effects, and prove contact in the game before signing off. The first slice is Sweep: jab → cross → sweeping kick → recovery. It must read through the camera the player actually uses, not just close-up.

| Role | Assignment briefing | Handoff |
| --- | --- | --- |
| Planner / integration | Pin the active Godot source and approved model. Recover any existing Codex prototype first. Keep Sweep separate from Breakthrough and Rebound; do not change input, targeting, damage, other leads or T11 without scope. | Exact refs and one named candidate. Keep shipped, staged and proposed work distinct. |
| Rigging | Preserve the approved rest silhouette, UVs and materials. Check hips, shoulders, elbows, fists, support foot and boot flex; spot cape/cuff clipping in full motion. Keep movement driven only once, not by both the clip and controller. | Skinned GLB, bone map, before/after rest renders, and clips keyed to that export. |
| Animation / gameplay | Make the guard, two distinct punches, planted kick and landing clear without flashes. In real Godot play, record windup, active contact or miss, and recovery for each beat. The game owns damage. | Uncut normal-camera play plus per-beat trace with target ID, physics tick, outcome and return to movement. |
| VFX / audio | Start after the motion-only proof. Impact effect and sound follow accepted contact; a miss can have a swing cue, not a hit cue. Reduced Motion can change cosmetics, not gameplay results. | On/off and Reduced Motion captures with matching gameplay traces. |
| Playtest | Use ordinary controls on the exact candidate. Test a full hit, whiff, early interrupt, target leaving range, obstacle blocking and return to movement. | Real gameplay recordings with source identity. Separate headless checks, rendered previews and results on a phone. |
| Independent critics | Review effects-off gameplay first, then compare effects-on and multi-angle diagnostics. Check sole contact/sliding, knee tracking, forefoot flex, fist path, silhouette, coat/cape, hit-to-pose agreement and recovery. Apply current policy, including exact 10 where mandated; missing evidence cannot pass. | Raw per-check findings, exact candidate and timestamps. Reject rather than score around a defect. |
| Repair | Reproduce against the same source, make a narrow fix, rerun the failed check and affected neighbors and send the new evidence back to the same independent critic. | Before/after captures and new candidate identity. Repair never self-approves; builders can continue separate assignments. |

## Readback before building or reviewing

Use these calibration cases in the assignment or review receipt:

- Big impact flash, but the boot visibly skates even with effects off: **reject motion**.
- The fist looks right, but the target was out of reach and damage still registered: **reject contact**.
- Turning on Reduced Motion changes the list of hit targets: **reject accessibility parity**.
- The combo looks good in a model viewer, but nobody has played it through real Godot controls: **not verified**.
- A repair has a new GLB or source hash: **rerun affected checks**. The old approval does not transfer.

Accept the first pilot only with independent gameplay and rig evidence on the same candidate. No rig or gameplay behavior is approved by this briefing.

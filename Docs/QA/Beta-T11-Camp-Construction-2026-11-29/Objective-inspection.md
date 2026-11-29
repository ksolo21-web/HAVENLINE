# T11 compact objective inspection prototype

This opt-in prototype exercises the actual field HUD, not a drawn substitute. It remains disabled in normal play. No objective is removed permanently; the inspection control opens the existing details, including the current unpaid amount and progress, and the fallback prompt returns when needed. Its tap area uses the HUD density-aware sizing rule. The camera diagnostic reads the visible panel, prompt, progress and button rectangles instead of assuming a fixed overlay.

A gesture that begins on the inspection control is handled before movement or pinch. Leaving the tap target cancels activation but retains ownership through release. A held dock finger prevents the objective finger from activating either control; it cannot start movement, pinch or payment. Resize, focus loss and inspection exit cancel activation. A focused button responds to Enter; Escape collapses the expanded details. TalkBack and full Tab traversal were not tested by this check.

## Evidence

- **97/97** focused checks passed. At the candidate shelter approach, the actual compact control leaves room for both the full-scale authored shelter and player at 2× in the four synthetic Fold7 Cover/Inner × Standard/Large UI configurations. The two expanded Inner configurations still cannot fit together at this zoom; details are deliberately available on demand rather than silently hidden.
- **207/207** existing accessibility checks and **57/57** existing fresh-profile Fold touch checks pass with the prototype disabled. The independent reviewer separately repeated all 97 focused checks and verified 57/57 in both control and candidate.
- [Exact test evidence](Objective-inspection-receipt.json). This is headless engine input, state, and projected geometry. It does not verify automatic shelter tracking, rendered visibility, device touch/assistive behavior, physical Fold transitions, or T11 approval.

## Reproduce

From the repository root with the Level 1 import cache ready:

```sh
profile=$(mktemp -d /tmp/havenline-l1-v3-objective-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
export XDG_CONFIG_HOME="$profile/xdg" XDG_CACHE_HOME="$profile/xdg" XDG_DATA_HOME="$profile/xdg"
godot4 --headless --fixed-fps 60 --path HavenlineLevel1 \
  --script res://tests/qa_t11_shelter_objective_inspection.gd -- \
  "--l1-disposable-profile=$profile"
```

Use Reference B 00:05.40–00:06.60 and 00:13.00–00:14.20 for the readable payment/presentation sequence, and 00:28–00:40 for the relationship between active camp pads, routes and gates. These are not evidence of a compact-objective design in the reference. Before production, prove the automatic camera/inspection handoff, rendered readability, touch and screen reader behavior on device, and visual quality on the same exact candidate.

# Tutorial and payment caption coexistence

Pinned to [PR #140](https://github.com/ksolo21-web/HAVENLINE/pull/140) at `08797b9a8247aff7f642aa89f0095664f8500acc`. The component witness loads that revision's exact `field_hud.gd` and `field_tutorial.gd` with previously imported assets from campaign tree `a37247866e4b5bac57306ed0f54675755675c8e0`. It calls the actual HUD and tutorial methods in the order of the hearth purchase: initial hearth tip, “Purchase complete,” next “Pay the camp expansion pad” tip. The purchase journal itself is not simulated.

- Original shows the new tutorial tip, but overwrites the gameplay caption, turns off event announcements, kills the original caption timer and takes the objective caption's header space. Seven assertions matched the expected reproduction.
- An isolated candidate removes only the duplicate gameplay-caption write (the persistent tutorial label and skip affordance stay). Seven assertions passed: both labels coexist and announce politely, the event keeps its own timer, and only the event expires. Neither launch logged an engine warning or error.

Reproduce: copy the pinned HUD and tutorial files next to `qa.gd` as `exact_hud.gd` and `exact_tutorial.gd`. For `candidate_tutorial.gd` use a copy of the tutorial with `tutorial-only-caption.diff` applied. Run Godot 4.7.2 with `--headless --fixed-fps 60 --audio-driver Dummy --path <existing imported HavenlineLevel1 project> --script <absolute path>/qa.gd`, then add `-- --fixed-caption` for the candidate. Use temporary XDG data, config and cache directories.

The next live check is to pay for the hearth with captions enabled and effects muted, verify that the payment event remains legible as the tip advances, then confirm the two actual utterances on Fold7/TalkBack. Confirm no duplicate tip and no clipping on both displays, including Large UI. Component live-region state is not device speech evidence. No runtime edit, PR change, or workflow change was made.

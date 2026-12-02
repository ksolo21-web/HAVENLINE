# Camp Move Back candidate (evidence only)

Base: proposed #117 merge 5b05f3c58eff08c098fa0849c4b7849f1d84fb24; Godot subtree 82afbc7218009de0909d50aee6d55bda24ace4ae. Godot 4.7.2 ed1daf0bf. No edits to PR #117 or executable repository files.

The HUD-only candidate suspends default quit while Camp Move is active, cancels pending Place input as soon as Back arrives, and defers closing and restoring the prior quit policy. [Godot Window](https://github.com/godotengine/godot/blob/ed1daf0bf/scene/main/window.cpp) sends the notification before its signal, and [SceneTree](https://github.com/godotengine/godot/blob/ed1daf0bf/scene/main/scene_tree.cpp) reads quit policy on the signal. Restoring it before the signal can quit on the same event.

Apply candidate.patch to a disposable checkout of the base, import the project, then run bash run.sh <imported game path>. The probe simulates tree notification followed by Window signal; it does not generate a device gesture. All 12 checks passed across two launches. The stale release was ignored, a fresh move persisted without a duplicate payment, and World Map Back remained functional. The unmodified placement probe passed 29/29 additional regression checks on the same overlay. ObjectDB leak warnings were printed on shutdown; no assertions failed. Candidate HUD SHA-256: 4c56bae775ac65d57dff6aada518ea278a80088d8779beca8acb7bfe07df0a1c.

Independent review and physical Fold7 Back/predictive gesture remain pending. Not merged or device-certified.

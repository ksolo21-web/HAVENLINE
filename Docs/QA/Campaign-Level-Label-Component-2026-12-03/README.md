# Campaign level labels: Godot component test

Prior [source audit](../Campaign-Level-Label-Cold-Reopen-2026-12-03.md). Godot 4.7.2 recreated the real Label and Button in fresh UI instances at Levels 1, 3, 7 and 10. The baseline calls the extracted `settlement_status` and `sync` methods from #137 at `b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2`. Supply sizing and reflow are no-ops; progress, exit readiness and save refusal are fixtures rather than serialized campaign profiles.

Baseline 12/12 expected observations: later active levels show Level 1, Continue remains at its initial Level 2 prompt, and persistence refusal still hides Continue. Candidate 16/16: the camp heading and Continue labels match the level, including accessible names, while save refusal still hides the button. No gameplay or price files changed.

Run in an empty scratch Godot 4.7.2 project with isolated XDG paths: `godot --headless --path . -s baseline.gd` and `godot --headless --path . -s candidate.gd -- candidate`. Next: carry forward as a scoped retest against real earned saves and check Fold7 width and TalkBack. No device validation implied.

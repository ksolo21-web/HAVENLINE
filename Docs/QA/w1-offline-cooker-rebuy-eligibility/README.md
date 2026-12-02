# World 1 Level 11 offline cooker credit: ownership and repurchase

PR #118 exact head `c6a9762c5a7735ae288234db6f108249043e7017`, pinned to Compass #119 `b9f0d0fa193c31da07866762814622d1c93581bf`. Both published verifiers returned RESULT: PASS on this head. Joined M2 passed all 48 increases (minimum +1 raw project bundle) and the joined verifier passed 27/27 guards.

This separate witness uses the T85 rev6 simulator and configuration from `dab2daa4f01222995bf5d2537ef71c0f877588e3`. Run `python check.py /path/to/pinned/sim`; the script verifies both input hashes and runs seven cases against the published simulator and again with a fixture-only cooker check.

The published simulator awards 79.2 meat in a capped Level 11 offline interval even if the player never owned a cooker, it was destroyed, or the player cannot fund its repurchase. The isolated eligibility check awards zero in those cases, preserves prior stock, and resumes the same 79.2 on a later interval once a successful 12-wood/8-stone repurchase is recorded. It does not award credit retroactively for the prior interval. Both variants grant zero in the Level 10 control.

These 14 scenario runs demonstrate a model assumption and a proposal, not Godot gameplay or an authorized retune. The test isolates one cooker; a production check must track credit per station so an intact smokehouse isn't accidentally disabled when the cooker is unavailable. No simulator, level rows, PRs, or production settings changed.

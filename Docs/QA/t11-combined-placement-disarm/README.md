# Combined Camp Move input tests

Exact base: PR #117, `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, distinct from its existing CI run 46539412971. This test used a local two-file overlay combining the counter restock/sale interlock and the defeat confirmation guard; neither was applied to the PR.

Godot 4.7.2 headless; nine disposable profiles, each with a fresh-process reopen. **102/102 assertions passed.**

| Suite | Checks |
| --- | ---: |
| Original focused placement | 29 |
| Existing counter restock | 11 |
| Late restock | 11 |
| Sale transition | 8 |
| Held confirmation through direct restock | 9 |
| Held confirmation through autonomous paid conveyor delivery | 10 |
| Unrelated cooker move remains available during counter sale | 10 |
| Held confirmation across display resize | 8 |
| Held confirmation during player defeat | 6 |

The same candidate rejected the stale Place releases for the counter and for player defeat, kept deliberate moves available in the controls, and preserved material and placement records on reopen. This is not independent review, full T11, physical Fold7, or performance certification.

Overlay SHA-256: layout `823cd49e3892ddf16de7681256c897a0df4b2566a92349031014667ecc4fb473`; HUD `b86a1abc30f7f6aef1764ceef373c728204187eec775f34d9183dbe93c0382dc`. Only the evidence is published here.

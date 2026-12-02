# T11 counter placement review: combined regression

PR #117 remains open, unmerged, with no reviews recorded at exact head `2d0dc4932bfaf3694cb1fc43d467539c094297b3`; CI run 46539412971 is green for that head only. The local two-file counter candidate is separate.

One candidate was exercised against 59 assertions: restock already in flight (11); restock beginning after preview (11); restock immediately followed by a real sale (8); and the unchanged focused Camp Move suite (29). The first, second, and focused suite were rerun on the exact combined candidate; the sale trial is linked to the same candidate bytes. Cold-process evidence is included for each. See `results.json` for the two candidate source digests and named assertions.

Review the preview transition as one operation: restock and sale should both block a counter move; a change of reason must never auto-commit; after both clear, require a fresh deliberate confirmation. Confirm unrelated assets still place, and that inventory, the one sale, and placement persist exactly once. This is desktop headless evidence. It is not independent critic approval, physical accessibility/device performance, or a live integration. No candidate source, PR, or workflow was modified by this evidence commit.

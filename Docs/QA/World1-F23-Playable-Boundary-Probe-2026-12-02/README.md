# F23: playable campaign boundary probe

This QA-only patch inserts 22 assertions into the exact #126 campaign driver at `3ab84c28a9d16a582db6744dade045d969a0faaf`. It leaves the existing route and handoff unchanged. At the first saved plank in Level 1 and on a separate-process Level 2 reopen, it checks the actual ledger after prerequisites are built, the four offer states, zero unwanted tender, and a quiet unpaid-tower raid clock with its full first-warning budget.

Apply `route-probe.patch` to a disposable copy of the combined Save18 + campaign exit + profile guard tree. Apply the separate F23 tender gate and paid-tower predicate candidates to that copy, not to the active PRs. Run the existing `HavenlineLevel1/tests/qa_level1_completion.py` (consult `--help` for its inputs and matching historical writer). Compare against the same scratch tree without those F23 candidates. Preserve all existing route checks; do not mark this proof complete until all three runs (baseline, tender only, both guards) execute and the negative-control failures match the static prediction: early offers for baseline, lost raid time after L2 for tender only, no F23 failures with both. This patch does not exercise L27, damaged towers, visible pad rendering, or partial legacy tender policy.

Verified here: `git apply --check`, applied content matched the prepared driver byte-for-byte, and reverse-apply check passed. The exact assertion helper ran in Godot 4.7.2 with fixture objects: 22 positive checks and all 4 injected failures detected. Full scene playback has **not** run with this patch. No production or PR changes.

Patch SHA-256: `0bd64df016442527e65223d1cea69910e97926501076512a7fd7c45f8105ff6b`.

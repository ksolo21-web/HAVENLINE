# T11 aisle rebuild repair and tier retest

**Still open.** This checkpoint combines the keyboard repair with a narrower conveyor rebuild. Final combined performance belongs to the T20 test build, not this checkpoint. The synchronous rebuild headroom, physical accessibility, authored shelter binding and independent visual sign-off remain open.

## Task-level performance

The aisle builder now marks solid cells only inside the bounding region of each blocker instead of asking every cell about every blocker. Collision radii and the 0.14 m grid are unchanged. In 12 tested relocations, the differential check matched **every** solid and public cell, all six service locations and all eight complete route polylines. The clean optimized code passed **44/44** paid-deck checks.

In 36 accepted alternating relocations, the uninstrumented keyboard+aisle candidate measured **130.056 ms p95** for a synchronous route rebuild, versus **178.427 ms** on the preceding baseline (roughly 27% lower). Placement plus save was 3.678 ms p95, and unchanged refresh 0.007 ms p95. This is an isolated headless CPU sample, not a rendered frame or phone result. Longer-than-frame stalls still require repair and task-level rendered retest; do not defer them to T20. Further work should target the public-grid flood/service checks and route/geometry generation, retaining the exact normalized in-flight stock, paths, sockets, placement and service access.

[Raw and summarized performance evidence](Optimization-performance.json) binds the baseline, patch and combined hashes, differential and regression.

## Catalogue and upgrade reachability

The paid tier route uses ordinary touch and an isolated save, with only the hearth and first expansion seeded. It buys starter, reinforced and advanced storehouse tiers from the current published recipe (10 wood bundles; 8 wood + 6 stone; 7 wood + 5 meat). Exact receipt counts, exit and re-entry, next expansion availability, paid bins and cold restore are exercised. One bundle represents ten display units. These are receipts and logical state, not independent visual scores.

[Catalogue readback and proposed separate shelter art-state criteria](Catalogue-readback.md) distinguish live tiers from the rejected historical placeholders. Proposed visual variants are not approved assets or live prices. The shelter must still have its own approved source, authored look and permitted T10 recipe/presentation binding. Scope is not complete until a real renderer and independent reviewer demonstrate these states on the exact candidate.

## Accessibility

The keyboard path remains independent of touch and uses the existing placement validator. Its controlled test covers selected and unselected Move states, normal and enlarged UI, keyboard selection and commit, touches and resize interruption. A physical Fold7, controller and assistive reader were not verified.

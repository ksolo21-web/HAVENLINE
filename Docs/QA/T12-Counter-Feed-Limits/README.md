# Counter feed limits on both live layouts

Godot 4.7.2 headless. Game tree `98452ed03810338e1c18132a50ea97e09cb99bc2`, same as #117 at `2d0dc493`. Run `bash run.sh <imported HavenlineLevel1 project>` against a disposable copy of the existing paid fixture.

- Wide receiver: eight stock places and eight staged-at-start meals available, but only four enter the serving feed (four ready at 2.417 seconds; a fifth is still not ready after 30 seconds).
- Constrained north counter at (-2, -9): real fallback route and three meals available, two ready at 1.033 seconds; a third is still not ready after 30 seconds.
- Eight checks. Real feed tracks and stock presentation, fixture quantities; no generated order, meal debit, sale or payment. The old ledger separately limits meal orders to two, so this does not show a defect in currently playable orders. It shows that increasing the ledger limit alone will not make large orders work.

PR #118 `c6a9762c` has its first five-item slot at L35 but no frozen typed basket. The existing simulation's round-robin first type there is meal; this is a boundary case to plan for, not a shipped five-meal order. L14's additional customer lane/queue does not by itself alter this feed.

Integration test: drive the approved largest meal basket from production at the wide and constrained bays; choose either a feed that stages the whole approved basket or explicit bounded staged batches within one order. Verify an honest customer request, exact single payment, no duplications or stalls, and correct state through cold reopen. Keep existing one/two-meal cases intact. No data, workflows, or runtime files changed.

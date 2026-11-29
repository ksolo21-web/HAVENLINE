# T12 first workstream: 10 worlds × 50 local levels

Implemented and tested an isolated QA preview for the updated campaign coordinate and release
scope. The preview is not the game progression engine, a level-content catalogue, a save schema,
or permission to ship.

## Two different authorities

- The [owner-directed 10×50 plan](https://github.com/ksolo21-web/HAVENLINE/blob/1e04d0dee0367c0dcfbb222047de7b7ef6b6b0ee/Docs/Production/WorldProgression/2026-11-28-10x50/WORLD_PROGRESSION_CONTRACT.json)
  fixes **10 worlds, 50 local levels each** and World 1 as the initial release focus.
- The [older production T12 packet](https://github.com/ksolo21-web/HAVENLINE/blob/a4e643aeb563b6f9cfda8b840c0651d13326eec8/Docs/Production/T12/FROZEN_SCOPE.md)
  still defines 100 global IDs and requires accepted T07/T08/T10/T11 evidence for activation.
  That does not turn the old count into current scope, and the scope change does not waive the
  activation gate. Keep the old packet and receipts intact. The production world/local namespace,
  legacy mapping, and save migration remain unapproved and must be reconciled with T14.
  A historical binding receipt is not authority on the newer Level 1 foundation.

## What actually passed

Eight tests, one of which round-trips **every one of the 500 planned positions**. The preview
keeps (World 1, Level 50) distinct from (World 2, Level 1), with internal ordering 50 and 51.
It rejects legacy `t12.level.*` IDs without an approved conversion; a legacy Level 51 is
not automatically valid as World 2, Level 1. Malformed and out-of-range input, changed source
bytes and world/owner/rollout drift fail checks. World 1's 50 positions are scoped separately
from the later 450. Nothing is unlocked by the preview, including at a world boundary.

## Keep moving without blocking T11

1. Author a World 1 matrix with T32: each of the 50 local levels needs a meaningful outcome,
   the authoritative in-game evidence that it happened, and any visible before/after plus
   useful functional gain. The source provides **five planning bands**, not exact unlock levels.
   Start with the proven opening loop and preserve useful earlier ideas as candidates, not by
   copying the hundred old rows into this layout. No new prices or unlock numbers are inferred.
2. For a world exit, distinguish plan presence, released content and an earned route. No
   automatic travel or reset is inferred from the local counter. Carry forward existing
   upgrade ownership, ordinary resources and saves; coordinate storage/production and route
   changes with T32's source catalogue rather than assigning equipment a model per world level.
3. On the actual integrated candidate, reconcile T10/T11 producer facts and save/receipt
   identities with their owners. Draft and test a versioned legacy map with T14 before
   implementing a migration. Do not set T12 APPROVED on the basis of the QA preview.

## Reproduce

Save the exact linked plan as `source.json` beside the code. SHA-256:
`dc14be6be6093851355d79ef095fd5a1de72520b9fbdf65d9cf4ce89422a6fa1`.
Run `python -m unittest -v`, then `python topology_preview.py source.json`.
The included JSON receipt describes position and release scope, not authored content.

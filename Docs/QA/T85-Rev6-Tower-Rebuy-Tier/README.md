# T85 rev 6: watchtower rebuy price resets, effective tier does not

Pinned T85 `dab2daa4f01222995bf5d2537ef71c0f877588e3`; draft #118 `c6a9762c5a7735ae288234db6f108249043e7017`. Run `python3 probe.py <pinned-T85-checkout> <PR118-checkout>`.

Four controlled tests use the first level where the draft starts with tower tiers 2–5. Only the watchtower is owned in the damage fixture. A forced loss produces the real Level 1 rebuy quote (12 wood, 10 stone). No money or stock is charged if unfunded; the funded replacement consumes exactly the quoted resources. But payment only removes the destroyed flag. Both combat and later repairs still derive the tower tier from the campaign level, not the replacement.

At L46 the replacement fires at the old Tier 5 cadence (4 damage every 1.0s) and its half-HP repair costs 3 wood, 4 stone. A local diagnostic substituting Tier 1 only after rebuy uses 3 damage every 1.65s and charges 3 wood, 2 stone for the same damage. Under the authored deterministic raid conditions both held the line in this fixture; this test does not establish how much the correction changes campaign pacing.

Integration acceptance: a newly paid Level 1 replacement reads Tier 1 for stats and repair quotes; historical campaign receipts remain intact; later paid upgrades rebuild the lost tiers in order and survive reopen. Extend to any equipment whose post-rebuy stats depend on campaign level, then rerun pacing separately. Evidence and differential only, no data or runtime edits.

# NS3 customer demand compatibility: pinned World 1 draft vs native market

Data: draft #118 at fdd03ff288d5984347769a8860b15ab208654283, Compass d0515872. Engine: PR #117 head 2d0dc4932bfaf3694cb1fc43d467539c094297b3, HavenlineLevel1 tree 98452ed03810338e1c18132a50ea97e09cb99bc2. Run `bash run.sh IMPORTED_HAVENLINELEVEL1 PINNED_DATA_DIRECTORY` with Godot 4.7.2. No game scene or save profile is opened. Positive and negative synthetic market inputs invoke the unmodified native sale and journal validators.

Across 507 order sizes in the 50 draft rows, 427 are above the native meal-only sale limit of two units, first at L13, and 326 exceed even the native three-unit order shape limit, first at L24. The draft specifies counts and sizes, not individual product selections. The first two threshold examples remain useful even if a pending retune changes the totals.

Funded one- and two-meal controls sell once, debit stock once and pass journal validation. Three meals fail the per-product cap; two meals plus one plank passes shape and funding checks but sale rejects the non-meal mix. Two meals plus two planks fails the order shape despite funds and valid individual quantities. Even a balanced completed four-unit single-order ledger fails the legacy aggregate check; a balanced three-unit example passes. No negative sale debits inventory or credits cash.

For an NS3 integration candidate, test request generation, sale and persisted receipt as a single contract: no unobtainable goods, no success with partial stock, one served-order credit for the whole order, exact debit/credit, and safe retry and cold reopen including legacy valid meal sales. Include a three-piece mixed request and a four-plus-piece request using real eligible goods on levels where the approved table needs them. Do not count items as completed orders or silently split a frozen order. FieldSave cold migration and actual level runtime are not exercised by this probe.

Evidence only. No regeneration of L11–50 rows, retune assumptions, PR or gameplay changes.

# World 1 Levels 11–50 market integration: source audit

**Finding:** The merged data specifies 591 eligible customer fulfillments across Levels 11–50, but adding those rows to the current runtime registry alone would not implement the intended market. The existing campaign order builder reads a level's portion sizes, then always makes a meal order. Both the direct counter acceptance and worker market path also gate on meal. The registry itself currently ends at Level 10. This is source evidence, not a gameplay result.

## Pinned evidence

- [Merged World 1 data at c7749caf](https://github.com/ksolo21-web/HAVENLINE/blob/c7749caf08782ef60b9bf2b00eb3a3816e540236/Data/levels/world1_l11_l50.json): all 40 rows include meal and non-meal types; every row's required fulfillment count equals its customer-demand count, and the total is 591. This is a total across eligible orders, **not** 591 non-meal orders. The demand-type lists are eligible choices, not proof of which type occupies a specific slot.
- [Current runtime registry at bde462d7](https://github.com/ksolo21-web/HAVENLINE/blob/bde462d7eda5cda3ec29ec8a0f40cd6fd2dfc927/HavenlineLevel1/levels/level_registry.gd#L4-L20): no Level 11 definitions are instantiated. [Campaign order creation and counter/worker filters](https://github.com/ksolo21-web/HAVENLINE/blob/bde462d7eda5cda3ec29ec8a0f40cd6fd2dfc927/HavenlineLevel1/field_settlement_loop.gd#L294-L340) are meal-only.
- First new types: Level 11 jerky via smokehouse (seven demand slots); Level 23 caravan via Caravan Post (eleven); Level 46 contract via Contract Board (twenty-one). Planks and blocks already appear in Level 11 eligibility.

## Acceptance handoff

1. Begin an earned Level 11 with no jerky. Verify that an unfinished smokehouse cannot introduce a jerky order, and eligible, obtainable alternatives still work. After earning the smokehouse and unlocking production, exercise an explicit jerky order through arrival, fulfillment, payment, and cold reopen. Use a targeted order fixture to verify the path without implying every natural run must roll jerky.
2. Repeat facility-not-ready / facility-ready cases at Level 23 and Level 46. Treat caravan and contract as configured order types, not invented inventory materials. Check the actual source recipe and paid receipt before activating that type. Also prove planks and blocks are supported by both player and survivor where authorized.
3. Verify one durable fulfillment/receipt per order, preserved active order or explicit reassignment policy after producer loss, and exit that cannot be faked by always substituting meals. Use cold reopen before and after a sale. Do not introduce new required quantities, coordinates, or fees.
4. Keep the [manual fuel witness](https://github.com/ksolo21-web/HAVENLINE/tree/b000b5edd5365d50da385ecabecb799e33892162/Docs/QA/World1-Earned-Level11-Well-2026-12-03) separate. It verifies fuel stock, not tender, production, or sale of jerky.

No runtime scripts, workflows, bills, or PRs changed by this audit.

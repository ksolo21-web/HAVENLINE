# World 1 survivor purchase identity fixture

This is a loader acceptance package, **not a loader implementation or a shipped defect in PR #118's level data**. The joined draft at `c6a9762c5a7735ae288234db6f108249043e7017` intentionally repeats `survivor_recruit` at levels 6, 14, 22, 30 and 38; each charges eight wood. The progression receipt key is (world, level, item). A replacement is a different transaction for an already-owned worker slot. It must not create a new slot or satisfy a scheduled hire. Each worker needs its own cash and cargo state.

Run `python3 build_fixture.py /path/to/pr118-checkout`; its stdout should match `fixture.json`. The script validates the joined draft facts and emits scenario inputs and expected outputs. Field names in the scenario are conceptual, not a required save schema. Accept only production-path results using actual save/reload, not the script itself as runtime proof. The legacy control is the [existing one-survivor cash witness](https://github.com/ksolo21-web/HAVENLINE/tree/5309474c1231ea0cfb197c256b2f1a33542e1ff9/Docs/Design/T12WorkerCashAfterDefeat20261201/). The starting 16 wood is test stock so both payments can be witnessed, not a balance change.

1. From identical disposable checkpoints, replace the fallen original or pay the scheduled L6 hire. Assert receipt isolation and reopen each branch.
2. A newly hired worker starts empty; the fallen original retains its separate three coins. Replacing the original after the hire must not change the new worker or reissue the hire receipt.
3. Let the recovered worker bank its original three once, repeat the input, and reopen. Track the global three-cash invariant across both workers and the house.
4. At L14, an L6 receipt sharing the item ID does not satisfy the L14 hire. A durable L14 purchase must add exactly one slot, cost exactly eight wood, and survive restart without replay.
5. On failed persistence, do not make a new worker visible, alter the existing worker's cash, or fulfill the level purchase. Retry from the last successful save and compare against the corresponding expected state.

No changes to #117, either level table, the save schema or the worker system were made.

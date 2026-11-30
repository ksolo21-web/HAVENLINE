# Same camp: watchtower and extra axes after the first bank deposit

On prospective Codex Level 1 commit `cec9ec89096b4e2bfb7494456f6b4a0c06da8980` (tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`), start from a copy of the earned banked state in [the preceding route](SAME-CAMP-RESCUE-SALE-BANK.md). This headless harness sends native touch and movement events: walk out the south gate, mine in the starter quarry, return to the extra-axes plot, turn back west to pass up the inside aisle, then approach the watchtower. It does not set the player position, add balance, disable the workers or edit the fixture. Both purchases happened and reopened with their exact independently recorded tender.

- Extra axes: 6 stone, 4 meat. Watchtower: 10 stone, 12 wood. Those are observed build-specific prices, not a new economy proposal.
- Eleven route/purchase/state checks plus three cold process checks passed. The first worker-delivery receipt, completed first sale, and banked cash were retained. Total proceeds grew naturally as service continued; the endpoint checks conservation against the actual earned sales ledger, not against a frozen one-coin fixture.
- The first attempted shortcut from the axes plot along the east edge did not reach the next point. The successful run uses the interior aisle near X=5.2. This is a verified alternative route, not a tile or collision fix.

[Exact route and receipts](fresh-defense-evidence.json). To reproduce, copy the same earned banked state to a private test profile with the required marker, point `T12_LEVEL1_PROJECT` at the exact imported project, set `T12_DEFENSE_PROFILE` and run `bash run-fresh-defense.sh`, then run it in a new process with `--tower-reopen`.

After both purchases, Continue still correctly stayed hidden. A partially funded saw plot is not a completed machine. Saw/drill production and the owl contact gate still need proof before a real current Continue run. Nothing here proves visual quality, target-device performance, final level placement, or historical Level 2 compatibility.

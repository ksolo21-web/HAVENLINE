# World 1 project offer and save admission

Read-only runtime compatibility witness, not a candidate loader or price change. Runtime tree: `98452ed03810338e1c18132a50ea97e09cb99bc2` (`HavenlineLevel1` at `461084002b78869c1d655f056ad278adc9cdf652`); data: draft PR #118 `fdd03ff288d5984347769a8860b15ab208654283`. This witness is pinned to that data digest and must not be used as a post-retune receipt.

Run with Godot 4.7.2 and an imported HavenlineLevel1 checkout:
`bash run.sh /path/to/HavenlineLevel1 /path/to/Data/levels/world1_l11_l50.json`.

## Observed

- The original stage registry configures and round-trips v17. Adding each exact project bill separately to a new registry rejected all 140 projects, including L11 bills using only known materials. Substituting a canonical ID to retain the original registry size also rejected.
- In a deliberately standalone inventory (v1, without production stage and settlement guarantees), 60 projects configure. The other 80 require steel; 40 of those also require frames. Removing just those new product keys makes all 140 standalone offers configure. This only isolates the resource registry issue; it is not a suggested bill edit.
- Staged restore rejects an extra unpaid project receipt even at zero stock. An unknown project ID cannot debit the native registry.

## Loader integration acceptance

Prove both seams separately. First, load an exact L11 project alongside the existing stage offers, partially fund it using the chosen transaction contract, and cold-reopen without losing either its partial balance or existing camp receipts. Finish once, retry the same delivery, and reopen again to verify no duplicate debit or progression. Then run the equivalent with the exact first L31 steel bill and first L41 frame bill: obtain typed outputs via the approved recipes, move them into the payable ledger, conserve inputs/outputs through debit and restart, and reject an unbacked product receipt. Run on the retuned rows once supplied. Do not read a standalone v1 component pass as a game-path pass.

Nothing on PR #118 or the runtime was changed.

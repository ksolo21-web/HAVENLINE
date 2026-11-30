# T12: paid rescue and first sale retained in one camp

This follows the genuinely earned [rescue and delivery save](FRESH-RESCUE-WORKER-DELIVERY.md)
with a single copied disposable profile, rather than reporting results from two
parallel save branches as one playthrough. Exact prospective `cec9ec89096b4e2bfb7494456f6b4a0c06da8980`
with the [one-file cooker review patch](../Cooker-guard/player-cooker-intake.patch).
The probe only steers and waits in the actual scene. It does not supply fake
currency, purchase receipts, scripted worker actions, or rewrite saves.

The same live camp retained the original worker wood-delivery token, upgraded the
storehouse, expanded east, built the cooker, produced two meals, and sold one for
one coin. At the instant first counted, the coin was in the till rather than in
the player's pocket. Do not infer who loaded the counter just because the
survivor remained active, or claim the separate later Continue milestone.

[Machine-readable evidence](same-camp-rescue-sale-evidence.json).

**26/26 assertions passed across four processes**, all Godot 4.7.2 headless, no
engine warning/error lines:

1. Sell one meal. One coin appears in the till; no cash is yet carried or banked.
2. Cold-reopen the till receipt with one sale and the same one coin.
3. The player collects the coin through the normal counter interaction, then
   takes it by ordinary steering to the warehouse apron. The bank earns one
   coin, not an additional one; the till, player's pocket and worker cash are zero.
4. Cold-reopen the banked coin and earlier rescue/worker token with no extra sale.

To reproduce, import the same isolated source with the named review patch.
Start with a copy of the legitimately earned rescue profile, imported in a marked
temporary profile using `--l1-disposable-profile=...`. Run the included probe once
normally, then restart with `--sale-reopen`, `--bank-after-sale`, and
`--bank-reopen`. No main/Codex/runtime release changed. The scripted simulation
is not a device benchmark and does not prove visual or audio acceptance.

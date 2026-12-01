# T11 recovery quote component (candidate; not wired to gameplay)

Base: [placement PR head 2d0dc493](https://github.com/ksolo21-web/HAVENLINE/tree/2d0dc4932bfaf3694cb1fc43d467539c094297b3). Policy source: [Compass reconciliation](https://github.com/ksolo21-web/HAVENLINE/blob/190be1acacb991dd461d6e9ef1a359bc20ef8c61/Docs/Design/t11-vs-t10-reconcile.md). The 35% and 10% parameters are Compass tuning.

- Cooker, saw, drill and tower with damage and positive HP: keep tier, repair free for up to 10% missing HP, otherwise round each current-price kind up after scaling by 35% of the missing fraction. Cost quantization can make the effective ratio exceed 35% for small costs.
- At 0 HP: quote the exact supplied Level 1 offer as a **rebuy**, with a Level 1 reset, not a repair. No mutation or spending in this component.
- Gates and fences keep their existing wood/stone repair bills at every damage level and never become a rebuy.
- Furnace penalty and truck salvage/rebuy integration are separate. This component does not decide or change them.

Godot 4.7.2 headless: `godot --headless --audio-driver Dummy --path HavenlineLevel1 --script res://tests/qa_t11_basic_recovery_quote.gd`. The standalone project fixture passed 78/78 assertions, including every positive damaged cooker HP, the free threshold and the HP 1/0 transition. This is not a placement, integrated transaction, device or release result.

## Live integration contract

1. Resolve an owned player's site and its authoritative tier and current and Level 1 prices; re-quote at commit time. Do not infer `repair` from a nonempty bill: a free repair is actionable and distinct from healthy or unsupported. The legacy UI and worker path both currently reject empty bills.
2. Preserve the local inside-camp, distance, occupied breach, pause and persistence admission gates. The existing worker auto-repair path must never auto-rebuy equipment. A rebuild purchase is deliberate; the old repair completion function cannot issue a rebuy receipt.
3. Persist debit, new generation/receipt, condition, and tier together or roll all of them back. Never reuse the original build receipt or charge twice on retries. Revalidate resource kinds and ownership against the native ledger before any mutation.
4. Run one native paid-cooker and fence test: damage, check free and paid repair boundaries, destroy, prove fence repair and no cooker repair, reject an underfunded or stale offer without debit, buy the Level 1 cooker once, cold reopen and verify exact stock, receipt, HP and tier. Separately test persistence failure and duplicate delivery. The current branch's protected raid/ledger/UI code and PR #117 are unchanged.

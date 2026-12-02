# World 1: gate damage across a level boundary

Data: PR #118 `c6a9762c5a7735ae288234db6f108249043e7017`, exact L01–L10 and L11–L50 JSON. Placement baseline: PR #117 `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, whose CI was green; this is not that placement check.

The authored maximum rises on 10→11 (26→50), 20→21 (50→52), 30→31 (52→54), and 40→41 (54→56). Both data files explicitly carry the raid clock and use a 300 s warning. The inspected data/specs establish the maxima, but do not select how already-damaged current HP maps to the larger maximum. This is an integration decision, not evidence of a live higher-level bug.

At 10→11, retaining 13 missing HP makes 13/26 become 37/50; preserving the damage fraction makes it 25/50. The repair percentage denominator and therefore the price can differ. Do not accidentally treat a pristine 26/26 gate as newly damaged just by retaining its absolute current HP. Do not silently restore a breach by adding the max-HP increase to zero.

Loader acceptance, once the policy is settled: exercise healthy, 13/26, and breached gates against the same outgoing checkpoint; include quiet and mid-warning saves; carry the pending timer without granting a fresh warning, damage offline, or debit. Compare two successive cold reopens for identical HP, breach/traversal state and repair quote. Include L9→L10 as a same-maximum control and L40→L41 as a later-band case. Preserve the authored max HP, data bills and raid fixtures. `python check.py <Data/levels>` characterizes the two source files, not the engine.

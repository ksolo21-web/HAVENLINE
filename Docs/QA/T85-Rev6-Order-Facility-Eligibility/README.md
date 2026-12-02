# T85 rev 6: when caravan and contract orders start

Source model `dab2daa4f01222995bf5d2537ef71c0f877588e3`, PR #118 data `c6a9762c5a7735ae288234db6f108249043e7017`. Run `python3 probe.py <T85-source-checkout> <PR118-checkout>`.

Four deterministic runs through Level 46, without raids or offline credit, crossed inherited inventory versus stock reset at each targeted level with baseline versus a local-only facility check. On the original run L23 sells its first caravan order at 260s (post funded at 640s) and L46 sells its first contract at 270s (board funded at 750s). The same ordering holds with zero opening stock. The original simulator checks saw/drill damage, not caravan post/contract board ownership.

If either purchase is meant to unlock its named order family, gate customer offer generation on the paid facility, with existing eligible orders available during construction. The disposable probe gates fulfillment only; it shows both levels can still complete all 11/21 orders in these four cases, not that queues, restart, raid losses or actual loader behavior are correct. If the facilities are intended only as exit milestones, document that instead. No data, prices, PRs or runtime changed.

# World 1: the reference model credits recruits before the player pays

The joined data in draft PR #118 at `c6a9762c5a7735ae288234db6f108249043e7017` correctly has one fewer survivor at entry than at exit on Levels 14, 22, 30 and 38. In each case the difference is an 8-wood `survivor_recruit` transaction.

The T85 rev 6 reference simulation (`dab2daa4f01222995bf5d2537ef71c0f877588e3`) selects the end count from the start of each of these levels. A matched passive tick before any recruit payment credits a surplus equivalent to 59.4 wood, 46.2 stone and 26.4 meat per active hour for as long as the unpaid worker is counted. This is a rate difference, not an estimate that the entire hour is spent before paying. The witness directly tests production, not simulated defense or live play.

Run `python3 probe.py /path/to/pinned/sim /path/to/world1_l11_l50.json`. The joined JSON SHA-256 is `99499c9501e8ea2b7c5144a28e429fb161a1197857b059dd11fc009aa0f60a70`.

Acceptance for the engine: the new survivor should not collect anything until the recruit receipt commits. Start with the inherited roster, confirm partial and failed writes do not create a worker, and require cold reopen to restore exactly one additional worker after full payment. This is separate from the hire-versus-rebuy identity test. Do not rebalance the authored bills from this probe. No source, level data or PR changes.

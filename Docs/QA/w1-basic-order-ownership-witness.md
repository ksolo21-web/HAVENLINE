# T85 rev 6: early orders before machine ownership

Pinned simulator and configuration from dab2daa4f01222995bf5d2537ef71c0f877588e3, byte-compared with their published files. Deterministic hands-on run, seed 8501, default raids. Instrumented successful sales immediately before the raw stock debit to log level, goods type, active campaign time and owned facilities. No production changes.

| Order | Published simulator | Diagnostic ownership check only |
| --- | --- | --- |
| L1 first meal | t=90 s, no facilities owned | t=540 s, hearth and cooker owned |
| L2 first blocks | t=810 s, no quarry drill owned | t=1,340 s, quarry drill owned |
| L2 meal | t=1,270 s | t=1,370 s |

Both runs finished all 50 levels. Active timings for L1–3 were 670/710/790 s in the reference and 670/720/780 s in the diagnostic. These are not device timings or a proposal to change accepted caps, prices or demand order.

To reproduce locally, in Run.run, immediately beneath `if machine_ok and self.stock[raw] >= gq:`, log `(L, g, self.t, sorted(self.owned))` before decrementing raw stock. For the comparison, additionally require `(g not in GOOD_MACHINE or GOOD_MACHINE[g] in self.owned)` in that same predicate. Leave every other predicate and configuration field intact. This tests sale credit, not when a request is enqueued. Forge's native loader still needs a separate acceptance test that unavailable goods can't be requested or fulfilled; this witness does not establish native behavior.

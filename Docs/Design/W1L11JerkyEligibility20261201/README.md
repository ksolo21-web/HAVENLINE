# Level 11 customer order eligibility

Evidence only. Source model T85 rev 6 `dab2daa4f01222995bf5d2537ef71c0f877588e3`; authored data PR #118 `c6a9762c5a7735ae288234db6f108249043e7017`. Run `python3 -I probe.py T85_TREE PR_TREE`. Add `--gate-jerky` to run a one-line counterfactual in a fresh temporary copy. Both traces use deterministic L1–11 simulation without raids, away income or daily gifts, not a real game build. Zero-stock clears inventory on L11 entry but preserves prior ownership.

| Starting raw stock | Baseline first jerky sale | Baseline smokehouse final step | Guarded first sale | Guarded final step |
|---|---:|---:|---:|---:|
| Inherited | 110 s | 390 s | 360 s | 340 s |
| Zero | 130 s | 400 s | 400 s | 380 s |

The source adds jerky to the candidate pool at L11 and the first simulated sale chooses it. The service check treats a station that isn't marked destroyed as available, without requiring that the smokehouse be bought. In both baseline runs the first jerky sale is credited even before paying the first construction step. All seven required orders still complete when a disposable service guard waits for the final smokehouse step. Timings above are model seconds from level entry and do not revise the public full-campaign pacing estimate.

For gameplay integration, distinguish an order whose product is reachable through an affordable plot from an order that can actually be served. Before the smokehouse final receipt, never debit raw meat as if it were jerky or credit a served order; an early request must not occupy every slot and block other attainable orders. Exercise inherited eligible goods, partial build, completed functioning smokehouse, destruction during a pending order, and repeat/reopen with exact payment once. Keep the approved level bills and demand count unchanged. No retune, engine edit or PR update.

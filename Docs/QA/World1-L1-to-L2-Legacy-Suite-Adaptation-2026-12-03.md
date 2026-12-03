# Keep the old regression coverage while correcting Level 1 timing

Exact [PR #137](https://github.com/ksolo21-web/HAVENLINE/pull/137) head `b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2`. Native baseline was 12/13, head is 9/13. The head reports the three newly red legacy suites below; the older completion suite had already failed. Ten source checks confirm scope. This is not an assertion that all four suites are obsolete or that their other checks now pass.

| Suite and exact stale setup | Preserve and adapt |
|---|---|
| [Purchase scene](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/qa_field_purchase_scene.gd#L125) buys tower and quarry in Level 1 and expects them in a fixed purchase order. | Prove both remain locked after their prerequisites in L1; prove a normal single purchase and cold-reopen at L2. Keep paid/retired visuals and optional automation assertions. Keep legacy fixture resume semantics separate from fresh campaign assertions. |
| [Multi-process offer route](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/tests/qa_build_offer_route.gd#L3) puts both in its Level 1 purchase list. | Stop its L1 phase at the actual exit contract. Keep partial payment/re-entry, receipt and replay assertions across the handoff; verify the later purchases once each in the L2 phase. |
| [Camp layout](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/tests/qa_camp_layout.gd#L167) opens quarry/tower before checking relocation. | Split L1 negative offers and L2 reachable relocation; preserve physical collision, loaded transfers, protected gates and both independent cold-process assertions. Do not silently delete the tower/drill tests. |
| [Historical completion](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/tests/qa_level1_completion.gd#L7) includes tower and quarry; red before the recent patch. | Keep failure-refusal/retry and exactly-one Continue; replace prerequisites with the 9 paid purchases and 4 earned receipts, not a looser shortcut. |

## Additional migration control

The candidate's [restoration](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/field_inventory.gd#L602) intentionally allows legacy offers among funded items while the [live unlock](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/field_inventory.gd#L278) blocks future-level offers. Verify two valid old-save controls from an exact prior game tree: (1) tower already owned at L1 needs no new bill, (2) partially paid quarry at L1 retains the paid amount and cannot accept the rest until L2. Assert that old visual/layout authority and issued resources agree after restart. On a **fresh** L1, neither item may be paid early. Do not label an inherited saved purchase as evidence of a fresh-campaign route.

Keep `qa_level1_loader_parity` (692/692 at the pinned head) and the newer strict campaign suites independent. No runtime, price, workflow or PR change.

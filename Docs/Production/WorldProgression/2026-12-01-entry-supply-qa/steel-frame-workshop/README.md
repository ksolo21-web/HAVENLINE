# World 1 workshop admission and input conservation

Read-only acceptance evidence for [data PR #118 at 7a0f652c](https://github.com/ksolo21-web/HAVENLINE/pull/118/commits/7a0f652c0e97229f71c8395ed9a401d083df94d5), and pinned [T85 recipe source at 75c1089e](https://github.com/ksolo21-web/HAVENLINE/blob/75c1089e5615eddce6214eaeb17b86f8025af63d/sim/economy_w1.json). No economy, gameplay, loader, or PR changes.

**The sequencing gap:** the first steel bills are at L31 and the first frame bills at L41. All four paid work orders in each of those levels already require the new product. The player must be able to produce or access the product independently of those bills, either before entry or before the first charge. A recoverable machine path also must not require its own output. This is an integration condition, not a finding that a playable level is broken.

| Draft level | Direct finished bill | If made from scratch | Plus unrelated direct order obligations already in this draft |
|---|---|---|---|
| 31 | 8 steel | 16 metal + 8 coal | 80 metal + 89 coal in total; 81 planks + 72 blocks stay distinct |
| 41 | 82 steel + 5 frames | 87 steel via 174 metal + 87 coal; 10 planks + 5 blocks feed the frames | 247 metal + 160 coal + 83 planks + 68 blocks in total |

These are exact **batch-accounting fixtures** using zero opening steel/frame, not performance or recommended-balance targets. Other bill keys are supplied as already available, with fuel costs deliberately not rolled into the coal numbers. Carryover steel/frame may lower new production. A shared input must not count twice toward a work order or another crafting/repair job.

Suggested native acceptance on the actual implementation:
1. Start with no new product and real prior-level entitlements. Open L31/L41, reach an independent producer, and fulfill the first order without free replacement output or an earlier prerequisite that also requires the new product.
2. For the exact-resource fixture, finish a batch, reserve ingredients for the next job, and restart while in flight. Verify reservations and committed debits cannot both spend that input; save/retry must never duplicate an output or receipt.
3. For each one-short fixture, stop at the rightful consumer with no negative balance. Supply the missing item and resume. Test shared coal with refinery contention separately under the applicable actual refinery contract.

`verify_workshop_inputs.py` validates the two published file digests, then conserves all typed bundles across the 20 L31–50 bills. It also proves an independent deficit of one metal, coal, plank, or block cannot settle each corresponding bill in this accounting model: **20 exact scenarios and 80 shortfall controls passed**. This is not engine proof, physical-device approval, a timing claim, or an instruction to change another owner's work.

## Reproduce

Fetch `Data/levels/world1_l11_l50.json` from `7a0f652c0e97229f71c8395ed9a401d083df94d5` and `sim/economy_w1.json` from `75c1089e5615eddce6214eaeb17b86f8025af63d` as exact Git bytes. Run:
```sh
python3 verify_workshop_inputs.py /path/to/world1_l11_l50.json /path/to/economy_w1.json
```

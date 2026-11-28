# T08 inventory and physical transfers

Runtime `acd8dbbde482e2ed59dc3722bc7ebcd78a8ce19e` is the review candidate for the existing Beta foundation. The transfer mechanics were reviewed on `a89738bc3e3ec6210a1696e231d0c9b62e4e0922`. The four-file successor adds the typed warehouse receipt. Both project trees were verified against 855 active Level 1 files. Main and planning PR 109 were checked before work.

Survivor cargo now uses the same logical carrying policy as the player. The work scheduler still uses trip duration, a destination’s demand and paid plot balances. Those limits control assignments. Each carried balance, including processed goods, stays exact in the existing save format.

Raw, processed and cash transfers use their own rack positions and destination anchors. The restored first timber claim and recurring helper pickups leave the genuine source mesh position. Worker warehouse, maker, counter and repair handoffs use the original ownership receipts. A customer can take landed food, and a collector can withdraw landed stock. Both become available on the fixed settlement clock. The cash pile is separate from goods.

## Verified play and regression

- Seven worker scenarios passed 65 checks. The test covers a 510-unit load in each of six raw bays, autonomous mixed deliveries, plot assistance, relocation, installed automation and cold service recovery.
- The processed and money tests passed 26 checks. All three owned processors produce valid products. A separate fixture preserves 504 each of carried planks, blocks and cooked food for a survivor. Players use the ordinary shelf interaction for money, including after a reload.
- The transfer pool tested 60 requested visual packets and reached a 48-active limit. Pending streams completed and custody remained exact. The 52-bundle player stream still lands in 53 fixed 60 Hz frames, with 27 distinct effect objects. These are component measurements.
- Normal touch input made one real customer sale, collected the posted bill on a separate approach and banked it at the actual loading apron. The original legacy route stops inside the withdrawal aisle and fails its old unload assertion on both revisions. The separate loading-apron route passes with exact balances and cold readback.
- All 95 simulated accessibility checks pass. Gameplay framing was captured at 480×820 and 3840×2160 in Ultra at 1.0 render scale. Both accept a genuine two-pointer pinch to 2×. This is software-rendered playback and layout evidence.
- The survivor clip records the first autonomous pickup and unload. It shortens transit between those continuous intervals and uses the gameplay camera orientation. The customer clip stages an opening camp and prepared food, then uses normal touch for the sale and collection. The processor and warehouse clips use discrete scenarios with staged approaches documented in the fixtures. Earlier clips are retained with their own source identities.

## Warehouse receipt follow-up

The portrait read showed a generic Stored label while the top row displayed the raw-material balances. After the last visual landing, the existing status card now shows each delivered finished type and its exact quantity for 2.4 seconds. Cash uses the same card. The labels and counts are available as a single assistive description. No extra interaction is needed. The new portrait clip, four regression suites, 26 processed-and-cash checks and 95 accessibility checks are tied to the successor runtime.

The independent review leaves the whole T08 reference gate open. See the [transfer review](Final-candidate-screen.md), [receipt review](Receipt-review.md) and [verification record](Verification.json). The consolidated performance run remains scheduled after T10.

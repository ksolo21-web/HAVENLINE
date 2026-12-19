# World 1 playtest · Levels 11–50

## Start at the camp

Complete Level 10 and press Continue. Open **Build → Level 11 work orders**. The first Smokehouse step shows its outstanding bill and the available bundles. Pay part, close the panel and reopen the save. Only the unpaid balance should remain. Materials already in transit are unavailable.

The panel lists the current work order, fulfilled customer orders, any separately required camp pads, daily goals and storehouse income. Use **Refresh balances** to see new stock. New work orders use this panel. The nine-axe upgrade at Level 12 and the Snow garage and Snow truck at Level 27 still use the physical camp pads. All required receipts and customer orders need to be complete before Continue.

## What to exercise

- Check the counter while stocked and while short of products. Jerky uses cooked meat. The caravan and contract use planks and blocks. Larger deliveries can require several paid handoffs. Only the final handoff completes the order.
- Finish an order, serve a full customer order and defend against a raid without a breach. These goals roll over at UTC midnight, with room for three days. Claim materials against outstanding timber and stone needs. A claim alone cannot complete a purchase.
- Check production after a break. Passive output runs at half rate for up to eight hours. Pay for the Level 21 storehouse upgrade to raise this to twelve. Existing stock stays intact. The four later recruits contribute to gathering.
- At Level 27 select rubber in **Workshop recipes**. It takes one crude oil every three seconds in place of fuel. Stop rubber to resume automatic fuel. The smelter at Level 31 unlocks steel and the frame workbench at Level 41 unlocks frames. These recipes run during play. Changing recipes resets unfinished time without charging inputs.
- Finish the Level 50 radio signal and all outstanding work and orders. Continue should return to the same camp. After reloading, World 1 should still be finished with no repeated completion and no Level 51.

## What the automated replays cover

The design source is `Data/levels/world1_l11_l50.json`. Run `python3 tools/havenline/level1/build_world1_campaign.py --check` to check the packaged data against it. To regenerate after an approved design change, run that command without `--check`.

Run each suite through `python3 tools/havenline/level1/run_level1_suites.py --only tests/<suite>.gd --out <temporary-directory>` in an imported Godot 4.7.2 checkout.

| Suite | Coverage |
| --- | --- |
| qa_w1_l01_to_l10_chain | Existing campaign and restart path through Level 10 |
| qa_world_orders | All 949 bills, 591 orders, partial payments, recipe timing, receipt conservation, production caps, raid pacing and save round trips |
| qa_world_orders_field | L10 through the final Continue in the live scene with the default offline adapter, Build panel payments and pending rewards |

The two later replays supply resources and advance sales deterministically. They do not measure the real gathering time or verify every route on a phone. Check those in a playthrough, along with portrait and cover-screen readability, save latency in a long-lived camp and frame time during a late raid.

## Presentation still needed

The existing camp, vehicle models, workers and enemy roster remain in use. Work orders without approved 3D assets are represented by their bills, receipts and available effects in Build. The later recruits deliver materials without additional walking bodies. Separate models, placement and animation for the new structures and crew remain with the art pass in [the Loom list](T85-rev6-loom-asset-list.md).

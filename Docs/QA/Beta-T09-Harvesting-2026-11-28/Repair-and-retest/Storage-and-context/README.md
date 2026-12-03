# Inventory and field HUD regression checks

Gameplay commit [0e05b0eb](https://github.com/ksolo21-web/HAVENLINE/commit/0e05b0eb4cda75795d87eb63160ce37a86a0dcfd) binds all 977 tracked project files. This is an intermediate T09 playtest revision.

The previous Storage screen omitted owned metal ore, coal and slate. A deposit of two fuel cans also reported twenty. Storage now lists every owned balance, uses literal units for fuel, and presents the same quantities to an accessibility reader. Both ordinary Storage actions stay reachable on the open and cover screen layouts. The focused regression improved from 13/26 to 26/26 in each of the headless and rendered checks. These are desktop renderings at the stated sizes. The separate custody test records the ordinary transfer into the actual shelf. [Storage tests](Storage-tab-verification.json) · [Custody](Deposit-units-and-custody.json) · [Open Fold](Native/fold-inner.jpg) · [Cover screen](Native/fold-outer-tall.jpg)

The combined tests exercised field context, HUD, physical warehouse controls, gate passage, wolf contact, tree depletion and mining. All seven exited successfully. Native adaptive playtesting subsequently found a compass obstruction which requires its own repair and review. [Original logs](Clarity-regressions.zip) · [Full source verification](Runtime-source.json)

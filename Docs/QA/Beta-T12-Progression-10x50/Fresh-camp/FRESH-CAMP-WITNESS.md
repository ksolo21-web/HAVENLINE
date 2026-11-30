# T12 fresh camp: hearth earned and restored

[Exact prospective Codex source](https://github.com/ksolo21-web/HAVENLINE/tree/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1), Level 1 tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`. Verified all 979 tracked project files against Git blobs before import. The separate test script supplies ordinary touch/drag events to the game, waits and reads state. It does not seed goods, place the character, invoke purchases, accelerate harvesting, alter the clock between physics steps, or pre-populate the save.

- **8/8 normal-input assertions passed.** From no save and zero stock, the character approached a real pine, earned wood from live contact and pickups, returned to the physical hearth floor, paid 20 wood bundles once, and got a built camp. Four wood bundles remained. The recorded route includes ordinary wolf interference; wolves held interaction focus over the funded pad until they were cleared. That game rule can delay building even when the player has enough wood. The measured 36.53 simulated seconds are from one route, not device performance, a representative human time, or owner approval.
- **2/2 cold-reopen assertions passed** in a new process with the same disposable profile: one paid hearth and the restored built camp. The successful writer emitted one Dummy renderer diagnostic after printing the successful witness; the reopen did not. This is no visual or audio approval. A prior center-of-pad attempt did not complete within its observation window; the repeated southern-edge path completed after clearing hostile focus. Neither is a general claim about every approach.
- **Still open: fresh play from there through first earned customer payment.** Do not confuse a carried meal, a paid order with cash in the till, a physical pickup into player/helper cash, and subsequent banking. Each transfer should be accounted separately with a verified cold reopen.

## Pacing budget, not measured time or campaign prices

On the pinned prospective offer list, the proposed witness through cooker, with paid rescue and first worker landing, requires at least **92 wood, 30 stone, and 6 meat bundles** (920/300/60 in raw display units). It includes the eight-wood rescue fee and one meal input, excludes optional purchase, and doesn't say who did the gathering. Sources: [native offer list](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_progression.gd#L37-L55), [sale](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_market.gd#L104-L116), and [cash pickup](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_goods_exchange.gd#L377-L399).

## Separate staged regression

The unmodified existing completion suite, using the prior build's own v3 writer,
passed its first 9 phases including durable interrupted cooker output. Phase 10,
at staged roast pickup, failed the existing combined check for durable held meal,
no sale and the expected remaining raw meat. The meal visibly entered the simulated
pack, but the staged check is not a pass. Its conditions are being separated rather
than borrowing the older Build 9 success or labelling it a demonstrated player-path
regression. That old v3 profile does not substantiate an older earned Level 2.

## Reproduce

Use an exact worktree of the listed commit and import its unchanged Level 1 project.
Put the included script and runner beside a directory named `candidate` containing
that project. The runner makes a separate marked temporary profile for the writer
and cold reader; never set it to a personal save directory. The JSON receipt binds
the witness, source project manifest and companion script.

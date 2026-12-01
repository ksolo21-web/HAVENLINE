# World 1 L11 fuel: native baseline and open gate

Game source: PR #117 at `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, game tree `98452ed03810338e1c18132a50ea97e09cb99bc2`. Draft levels: PR #118 at `7a0f652c0e97229f71c8395ed9a401d083df94d5`.

The actual starter storehouse on this runtime converts one crude-oil bundle to one fuel bundle after 1.65 seconds, without any coal or truck ownership. The engine keeps a distinct receipt for every refinery batch. In the fixture, the first half-cycle credits nothing; three complete cycles consume exactly three crude and save exactly three fuel, and a fourth empty cycle creates no output. All stock reloads in a distinct process. Tests: 10/10 write and 2/2 cold, Godot 4.7.2 headless.

This pins the **baseline behavior**, not the intended L11 unlock or balance. The probe seeds the three crude receipts and calls the real refinery advance; it does not prove an on-foot oil harvest route, fuel availability in the installed mobile build, truck refueling, the four separate coal bundles in the L11 bill, or any T85 final recipe. Do not count truck tank fuel as stock. If the integrated recipe changes, preserve a reachable source path from zero stock and no drivable truck; validate acquisition, input consumption, native deposits, bill ordering and restart in an unseeded route through L10→L11.

Run the sibling `native_l11_fuel_baseline.gd` as an external script against the pinned game project with a fresh disposable profile, `--t11-place-write` then `--t11-place-read` in a distinct process. No data, runtime or PR changes.

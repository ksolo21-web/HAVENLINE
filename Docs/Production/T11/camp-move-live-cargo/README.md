# Camp Move: real storage flight overlap

Exact negative control: `b1a61d4d03d221ff3c0ec747f1c3206e99ba8d47` on the separate Camp Move save candidate. No PR #117, main, protected modules, or workflow changes. Not a release or platform performance check.

In the real field scene, a joystick visit to the depot sent one wood item from the player to the shelf (native Carry flight, 0.28 simulation seconds). The warehouse was paid in the fixture; the flight was not injected. While active, the real Camp Move controls correctly said to wait and refused confirmation. The old HUD did not update after landing, so touch placement remained disabled even though the wood was already banked.

The new HUD refreshes controls only when the native flight queue crosses empty/nonempty, while Camp Move is active. Confirmation still independently guards against live transfers. An earlier disabled press cannot be activated by releasing after the flight lands; the next new tap can place. A fresh process proves the wood and cooker placement survive together with one cooker construction receipt and no carried duplicate.

Headless Godot 4.7.2, fixed 60 simulation FPS: 8/8 live, 1/1 cold (new patch). On the negative control five live assertions passed; only HUD readiness failed. The movement/transfer test uses one unit and does not prove concurrent conveyors, survivor handling, combat, or physical-device responsiveness. The existing placement suite separately remained 29/29 on the HUD patch. These are author-run checks, not an independent approval.

To reproduce from an imported exact checkout, use the included probe. Set isolated XDG cache, data, and config paths, prepare a new /tmp/havenline-l1-v3-XXXXXX directory containing a file named L1-DISPOSABLE with HAVENLINE-ALFRED-V3-DISPOSABLE and a trailing newline, then use the same directory across the two commands:

```sh
godot --headless --fixed-fps 60 --path HavenlineLevel1 --script "$PWD/Docs/Production/T11/camp-move-live-cargo/probe.gd" -- --t11-place-write --l1-disposable-profile="$PROFILE"
godot --headless --fixed-fps 60 --path HavenlineLevel1 --script "$PWD/Docs/Production/T11/camp-move-live-cargo/probe.gd" -- --t11-place-read --l1-disposable-profile="$PROFILE"
```

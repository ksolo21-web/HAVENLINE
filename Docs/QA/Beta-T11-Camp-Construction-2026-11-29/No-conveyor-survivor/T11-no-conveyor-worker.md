# T11 | Keep the shelter out of survivor routes before conveyors

**Isolated gameplay prototype, not a shipped shelter.** Pinned Godot project [cec9ec89](https://github.com/ksolo21-web/HAVENLINE/commit/cec9ec89096b4e2bfb7494456f6b4a0c06da8980), `HavenlineLevel1` tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`. Neither paid-conveyor search from the earlier series applies before a supply or meal line purchase. These disposable profiles came from native earned T12 witnesses, with a rescued survivor, eastern expansion and no conveyor purchases. The shell dimensions and location are the previous reviewed reinforced layout: XZ center (-3.50, 2.325), width 2.78 m, depth 2.54 m. No visual mesh, price or purchase is added here.

| Configuration | Input | Checks |
| --- | --- | ---: |
| Genuine loaded survivor | Paid saw/drill Level 1 save, 10 meat in the survivor ledger | 12/12 |
| Genuine empty survivor | Same progression lineage after Continue to the existing Level 2 preview, survivor pack empty | 12/12 |

Both copies use native, non-conveyor routing. Tests place the actual survivor at fixed coordinates, call its pre-existing movement controller, and temporarily provide a separate Camp Move route graph that marks the shell as occupied. The existing paid state, save bytes and actor transform are checked unchanged after the test. This is an assigned path test, not autonomous dispatch or resource transfer; no physical-device or character-art claim.

- Without the footprint registered, the controller walks approximately 3.65 m straight across the shelter site. Updating the paid-conveyor route grid alone is not enough: the ordinary non-conveyor movement branch needs its own obstacle.
- The candidate succeeds in both directions, clears the shell by at least 0.307 m, and rejects an interior destination rather than issuing a walk through the wall. The paired routes run approximately 6.6 m.
- From the west-side probe, all four markers can be reached by the native controller: warehouse apron, customer service, cooker inlet and cooker outlet. The logs show that the first-waypoint check was followed by full motor travel rather than inferred service reach.
- Existing gate routes from the west side to the southern snow and back still reach each leg with no shell-interior steps. This subtest steps the existing automatic gate controller alongside the motor; its initial iteration with the gate clock stopped could not cross the closed leaves and was not treated as a game routing defect.

Replay with `T11_LEVEL1_PROJECT=/path/to/exact/HavenlineLevel1 T11_EARNED_PROFILE=/path/to/marked-disposable-earned-seed bash run.sh [--expect-real-cargo]`. The script only runs against a disposable copy. Input SHA-256: loaded `305b823e3a86d53628301a2261e663e030b22dbc22b2bed38991e1e56a5ff226`; empty `3242d9fe1e9ba2d36a0a2570d273754369ee3d850c0bcc0cc8b77c596371b6c8`.

Next integration concern: one owned-shell registration should invalidate both camp and conveyor routes on placement/restoration. A preview must never become an obstacle; a commit must not close over an occupant. Verify those lifecycle rules, actual autonomous jobs and stock conservation with ownership wired to the live T10 transaction. These checks do not approve that integration, the shelter catalogue, or T11 closeout.

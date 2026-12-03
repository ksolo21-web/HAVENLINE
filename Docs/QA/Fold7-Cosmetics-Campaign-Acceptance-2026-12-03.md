# Fold7 cosmetics + campaign-save acceptance

Source baseline: store PR #123 at `72f16b9bebfb5b7b61fe4686062a64b349811a1a`, campaign #137 at `c751336490b2c848c2005e244d555f01802c66cf`, live character #135 at `ce255745f776dfd7c0bb180e6210aa38f63f3551`. Those are separate tests, not combined-build evidence. This checklist changes no PR, workflows, or published policy.

## Export matrix

| Private QA package | Release-mode control |
|---|---|
| Explicitly enable fake billing for this test artifact only. Record merged source/tree, applicationId, versionCode, signer fingerprint, APK hash, debug flag, custom Godot feature and observed adapter. | No fake-billing feature or debug mode. Confirm the Play stub shows four unavailable items, applies only the free look, and does not edit any existing fake-grant sidecar. |
| Never use the owner’s only save for purchase/refund testing. Use a disposable profile, or an explicitly isolated copy with an independently verified recovery method. | Never infer a public release is approved from the QA artifact. Verify that signed artifacts have the intended flags; APK signing alone cannot select the adapter. |

## Required acceptance cases

1. **CS-A9, no sidecar.** Cold open a known v17 profile without `field-store.cfg` in the v18 integrated build. Compare a canonical campaign state before and after, ignoring only explicitly expected migration fields. Verify receipts, ownership, balance, and earned progression. Confirm no false entitlements.
2. **CS-A9, existing fake grants.** Use a second known v17 profile with an equipped coat, truck paint and garage paint. Cold reopen into v18 with fake billing enabled. Record the same campaign invariants and all three equipped states. Switch coats, refund the active coat, and cold reopen again. The coat must revert to the free look; both paints, their entitlements and the campaign digest must remain unchanged. Do not compare v17 and v18 bytes for equivalence; compare canonical migrated state and compare the v18 digest immediately before and after cosmetic-only actions.
3. **CS-A11, supported device.** On the integrated private APK, use the actual Fold7 cover and inner displays. Once the store is available, grant and toggle Ember, Spruce, the truck paint and the garage paint. Confirm reapplied materials on the live lead and the actual vehicle surfaces. For paints, record an earned L27 garage/L28 truck scene or label a retained-vehicle fixture as such. Record one complete off/on cycle for each item on both screens. Free look remains selectable; changes must not affect gameplay state.
4. **Coat and character joint regression.** Use the same Character 1 mesh as the integrated game. Capture idle, walk/run and active tool use at gameplay distance with a coat applied. The T88 fresh-model material test alone cannot verify the new live rig.
5. **Input boundary.** In a disposable profile, tap the store while Camp Move is active and after leaving it. Confirm the active mode owns its inputs and only the intended transaction occurs.

Store gating source: [boot and feature checks](https://github.com/ksolo21-web/HAVENLINE/blob/72f16b9bebfb5b7b61fe4686062a64b349811a1a/HavenlineLevel1/store/store_service.gd#L24-L56). Replace the stale hard-coded v17 comparison in a future integrated acceptance test with a comparison against the expected schema for that build; never delete the preservation assertion. No APK, device run, or real billing test was performed for this checklist.

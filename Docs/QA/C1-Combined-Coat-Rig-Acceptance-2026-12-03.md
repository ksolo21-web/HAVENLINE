# Character 1: combined import, cosmetics and gameplay acceptance

Exact inputs: cosmetics [#123](https://github.com/ksolo21-web/HAVENLINE/pull/123) `72f16b9bebfb5b7b61fe4686062a64b349811a1a`, rig/contact [#135](https://github.com/ksolo21-web/HAVENLINE/pull/135) `ce255745f776dfd7c0bb180e6210aa38f63f3551`, campaign [#137](https://github.com/ksolo21-web/HAVENLINE/pull/137) `b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2`. Ten source checks only. No integrated import, capture, rendered pass, or merge verified.

## Why this needs one build

The 55/55 cosmetic suite loads [Character1Fresh.glb](https://github.com/ksolo21-web/HAVENLINE/blob/72f16b9bebfb5b7b61fe4686062a64b349811a1a/HavenlineLevel1/tests/qa_cosmetics_t88.gd#L158). The contact candidate uses `Character1CoatA190`. [Cosmetic application](https://github.com/ksolo21-web/HAVENLINE/blob/72f16b9bebfb5b7b61fe4686062a64b349811a1a/HavenlineLevel1/store/cosmetic_apply.gd#L59) requires literal mesh/armature names, surface 0 and a matching UV0 mask, and [the cache](https://github.com/ksolo21-web/HAVENLINE/blob/72f16b9bebfb5b7b61fe4686062a64b349811a1a/HavenlineLevel1/store/cosmetic_apply.gd#L130) returns the first derived mask without an asset key. [The menu](https://github.com/ksolo21-web/HAVENLINE/blob/72f16b9bebfb5b7b61fe4686062a64b349811a1a/HavenlineLevel1/field_store_menu.gd#L242) saves the selection before applying the look and displays “Selected” without inspecting the result. An equipped receipt and a successful visual override are different evidence.

## Single-candidate release witness

1. Capture the combined SHA, actual imported scene path, model/LFS hashes and material, surface, UV0 and texture dimensions from the **live** model. Verify the equipped mesh/skin are the ones visible on screen. Use known good Fresh only as a control; do not assume its pixel coordinates map to the tall rig.
2. From matching front/back/normal gameplay cameras, capture default 18617, Ember and Spruce. Confirm tint follows shell/placket while face, fur, hands and boots retain intended color. Cold start with no look, equip each in both orderings, unequip, re-equip and cold-reopen once in each look. Document first-equip and equipped-boot timing. If multiple valid meshes can load in one process, exercise both load orders to validate that the mask follows the correct albedo; record a missing-mask/no-match negative without presenting success or confusing that with ownership.
3. Treat [lock script results](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/tests/test_w1_locks.gd#L14) marked `pending_c1_swap` as unverified, not green. Measure actual live height against 1.90 m, axe and pick visual scales against uniform 0.50, each orbital tool and the held tool against 0.95 m length, and actual storehouse opening 2.12 m with a live carry walk-through. Measure the rigs and scene, not only a configuration constant.
4. Use the same build for player walk/run and orbit at gameplay zoom; companion double grip, contact and stance; lateral ore/slate approaches; and earned L6 haul. Retain actual tool hit and carry receipts. Existing 990 stance samples and native 15/15 companion do not replace those captures or settle the older orbital suite. Independent art/animation approval remains at least 9.5/10. No physical Fold7 performance or TalkBack inference from software-GL.

## Source checks

- Existing cosmetic suite uses Fresh asset
- Exact import names guarded
- Surface 0 is explicitly used
- Shader assumes UV0 and Fresh albedo
- Derived mask is global singleton
- Wardrobe exposes result
- UI records the configured look before rendering
- UI success after rendering does not check result
- Current contact review names different rig
- Green lock smoke prints unresolved geometry

This handoff has no executable change and requests no external contact.

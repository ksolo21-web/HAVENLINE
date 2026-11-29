# T11 combined depot, conveyor, journal and construction QA

**48/48 Godot checks passed across four separate processes.** 19 funded writer + 7 cold reopen;
17 one-stone-short writer + 5 cold reopen. This is **not** a production integration or
a shipping recipe. It uses isolated copies of the same native camp and an explicit synthetic
construction receipt. No production save, recipe, workflow, APK or public deployment was changed.

## What the combined run proved

- The runner physically walks 16.723 m from the normal restored spawn through the gate, to the
  storage apron, and to the shelter's exterior arrival. It emits actual Godot touch input via
  the field controls. The only seeded items are in carried inventory. The normal receiver
  sends visible in-tree packets through native carry-to-storage, and the ordinary journal
  persists the deliveries before a shelter receipt exists. No direct fixture deposit calls,
  teleport, paused conveyors or suppressed native autosaves are used.
- The existing conveyor takes wood at tick 155, after the first native deposit (153).
  That wood enters the hopper; the shared feeder takes stone at tick 268. This is why the
  initial attempt with one extra wood but **no extra stone** was denied at the exterior site.
  It was a conflict between real consumers, not a dropped packet or a payment bug.
- In the funded run the synthetic carried seed is three wood and two stone. All five units
  are deposited naturally. The player enters the exterior site at tick 271. After the feeder
  takes its inputs, exactly two wood and one stone remain in the store; those pay once at
  tick 317. One independently seeded carried wood, one hopper wood and one conveyor stone
  survive unchanged across that debit. Raw goods plus the explicit construction sink reconcile
  to four wood and two stone on both sides of the payment.
- The otherwise matching run starts with one fewer stone. That stone still reaches the belt,
  and the shelter request correctly remains **stored shortage**. No construction attempt,
  receipt or payment was made. The ordinary warehouse/conveyor save still advances and reopens
  intact. A second process separately reopens each writer's exact final primary hash.
  Only the funded profile hydrates the exact authored starter model; no reveal is assumed.
- The funded writer sees ordinary persistence advance after payment as native work continues;
  continued standing leaves the construction attempt/commit count at one. No feeder priority
  or reservation policy is added. Production UX should clearly show **current available stock**
  at the authorization boundary, and any separate resource-reservation rule remains a design
  decision, not inferred from these QA quantities.

## Reproduction and limits

Start with the isolated staging setup for [physical depot delivery](../Native-depot-delivery/T11-real-depot-delivery.md).
In that marked staging copy only, apply `native-save-enabled.patch` and `native-work-enabled.patch`
with `patch -p1`; the resulting field settlement script matches the pinned native source blob
`5190085292f8bfe981b3498c6e4b388ca4f25bf5`. Keep the previous private synthetic ledger and
reviewer. Copy the new GDScript beside `real_depot_delivery.gd` under `qa_t11_delivery/`.
Add root marker `QA_COMBINED_FLOW_MARK` containing `T11-COMBINED-FLOW-DISPOSABLE` with one newline.
Set `T11_SINGLE_PROJECT` and `T11_PAID_FIXTURE`; run `bash run-flow.sh` then
`T11_MODE=short T11_RUN_EXTRA=--t11-exact-shortage bash run-flow.sh`.
The runner validates the original synthetic source fixture and native journal hashes, uses
fresh throwaway profiles and verifies the source fixture is unchanged. The machine receipt
includes the rejected initial assumption, writer/reopen hashes, events, stock and attempt counts.

The shipped camp still needs accepted T10 binding/catalogue, normal device performance,
physical touch accessibility, door/collision and full animated/synced audio critic review.
See [target-device first visible frame protocol](T11-device-first-visible-frame.md).

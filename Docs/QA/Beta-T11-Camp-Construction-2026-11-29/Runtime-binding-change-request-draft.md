# T11 runtime binding: integration-owner review draft
**Decision requested, not an approval or an implemented binding.** Use the existing shared authority and keep the historical T10 stored-only semantics. This draft does not select a live bill, open a live offer, modify T14, or attest a dependency as approved.

## What can be integrated
The current Level 1 playable entry is `HavenlineLevel1/field_opening.tscn`. It does not use the historical `HavenlineGodot/scripts/simulation.gd` implementation. Level 1's existing staged arrival payment is not equivalent to the protected T10 rule: native legacy arrivals may pull from carried stock and pay incrementally, whereas the shelter transaction requires an entire exact recipe from delivered stock. Do not port a second balance ledger from the historical simulation, call the legacy staged-spend route for shelter, or reinterpret any historical fixture's raw quantities as a real bill.

Preferred binding for the integration owner to review: retain Level 1's sole `Inventory` and verified `FieldSave` as the authoritative owners. A pure preview reads a stable copy of delivered storage. The prepared T10 intent contains the approved ordered positive bill, exact target/edge and revision. The integration owner stages the complete new inventory and bounded canonical receipt together in the existing journal flow before publishing paid state. Exact replay returns the retained receipt without debit, a crossed revision or mutated intent fails closed, and re-opening the file hydrates the installed stage independently of whether the optional animation played. All unrelated native plot settlement stays on its existing path. T14 decides component compatibility and save migration before that path can consume real saves.

## Owner inputs required before enabling
| Input | Required binding | Why not prefill |
| --- | --- | --- |
| Dependency and custody | Exact approved T08/T09/T10 integration commit/tree; integration owner and T14 owner disposition; regression scope and review receipts | Current historical approvals and beta rehearsals are not approval of the exact live combined build. |
| Starter and reinforced content | One stable target, exact pre-build → starter and starter → reinforced edges, prerequisites, actor/offer access, exact integer delivered costs and agreed raw-unit/bundle conversion, obtainable supply links | Approved art and historical fixture values do not authorize production prices or an economy route. |
| Placement and installed effects | Decide one shared initial site before purchases, orientation and clearances; validate actual physical collision, safe approach, and any intended protection/utility or explicitly no effect | The placed model is still an isolated fixture; no real upgrade moves an existing placement. The rendered front leaf is not proof of a usable door. |
| Compatibility | Explicit accepted older-save behavior, bounded receipt retention, restore/default rules and non-corrupt handling of unknown versions | The existing unmodified native Inventory exact-shape/conservation guard will not consume a new receipt sink. Older protected profiles are not test input for the prototype. |

## Release evidence required on one exact candidate
1. From normal player input: open two site states, observe preview without debit, deliver stored-only stock, verify one atomic build; exercise a shortage and rejected write without hidden debit or premature visual. Retain current resource/route behavior and ore/fuel balances.
2. Inject one interrupted write before publication and a distinct stop after commit but before presentation; cold restore exact bill, target, receipt, stage, stable collider and appearance, with no replay debit. Do not conflate process-stop, app pause, and power loss.
3. Replay through both authored tiers using actual delivery, with distinct readable visual stages, equivalent reduced-motion/no-audio cues, synchronized game-bus sound and real movement/collision. Review four angles, normal and close zoom, tablet/Cover/Inner input with physical accessibility support, and task-level device frame pacing. Final combined performance remains after T20.
4. Capture independent scope coverage across T11's C2, C3, C4 and C6, with the current minimum of 9.5/10 in each required dimension; rerun impacted baseline tasks and address open invalidations before calling the combined result approved.

## Verified groundwork
- [Authored reinforced candidate and matched comparison](../../Design/CampShelter/2026-11-29/reinforced-review/README.md); [paired paid test-camp stills](Reinforced-door-view/T11-reinforced-door-view.md). The latter are narrowly scoped 9.5/10 placement stills, not passage or live transaction.
- [Native journal interruption rehearsal](T11-native-journal-recovery.md) uses a QA-only composite envelope with separate historical ledger; [single native ledger proof](Single-ledger-review/T11-single-native-stored.md) stages exact debit and static hydration with only fixture pricing. Neither ships.
- [Desktop camera CPU and bounds parity](T11-baked-anchor-perf.md), not mobile accessibility/render/pacing.

Protected sources: [T11 ownership and scope](../../Production/T11/FROZEN_SCOPE.md), [T10 authority contract](../../Production/T10/POST_T09_ADAPTER_CONTRACT.json), [T10 post-T09 integration handoff](../../Production/T10/POST_T09_CHANGE_REQUEST_TEMPLATE.json), [active visual invalidations](../../Production/APPROVAL_INVALIDATIONS.json).

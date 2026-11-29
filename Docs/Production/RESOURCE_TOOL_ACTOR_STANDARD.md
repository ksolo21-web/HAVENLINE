# Havenline Resource / Tool / Actor / Animation Standard

This standard supplements `Docs/Production/HAVENLINE_BUILD_PLAN_V2.md` without changing approved T01-T04 work or the already assigned T05 frozen scope.

## Current whole-game forward requirements

Apply the [gameplay-depth standard](GAMEPLAY_DEPTH_STANDARD.md), [18-requirement contract](GAMEPLAY_DEPTH_CONTRACT.json) and [task responsibility crosswalk](GameplayDepth/2026-11-27/TASK_GAMEPLAY_DEPTH_T01_T80.md) to new or modified components. They extend useful survivor assistance to the complete human work cycle, explicitly cover delegated plot payment and substantial mixed loads, require distinct useful companion roles and complete actor/equipment animation, and require a worthwhile purpose for each introduced item or currency. Existing frozen scope and historical evidence retain their original meaning; changes use the existing owner/scope process.

The [dated source audit](GameplayDepth/2026-11-27/README.md) records unresolved canonical/foundation/render mappings and the `T23_FREEZE_REQUIRED` survivor-profile gap in metal/fuel. A registry's `production_ready` flag or schema pass does not certify those gaps, actual animations, the whole economy or gameplay. New planning checks verify source/inventory consistency only. Freeze each introducing task's useful contract before its integration, then let T31/T33 integrate those established contracts without adding a backward dependency.

## Purpose

Havenline must never introduce a resource, helper, survivor, core companion, animal companion, tool, or weapon whose usable gameplay action is undefined or whose production animation is a generic placeholder.

The repository therefore uses three machine-readable contracts:

- `Docs/Production/RESOURCE_ACTION_REGISTRY.json`
- `Docs/Production/ACTOR_CAPABILITY_MATRIX.json`
- `Docs/Production/ANIMATION_ACTION_MATRIX.json`

These contracts are forward-governance inputs to task packets and candidate closure.

## Non-disruption rule

T05 is already assigned. This standard does **not** expand or rewrite the current T05 frozen scope.

If future T09/T16/T19/T21 work needs a physical tool asset that T05 did not create, that later task must either:
1. author it inside its own permitted scope/path, or
2. create a structured change request for the appropriate shared asset path.

No current T05 candidate may be rejected merely because this forward standard was introduced after T05 assignment.

## Resource contract

Every production resource must declare:

- resource class;
- collection method;
- required tool/method profile;
- player animation profile;
- helper/core-companion animation profile;
- survivor animation profile;
- visible carry presentation;
- contextual delivery destination;
- tasks that require it.

A resource introduced by a future biome cannot become production-valid until its registry entry is complete and `production_ready=true`.

No generic fallback such as “use axe for everything” is allowed.

Current opening resource intent is:
- wood -> axe/chop;
- stone -> pickaxe/mine;
- metal -> mine or dismantle; exact production tool is frozen by T09;
- fuel -> extract or salvage; exact production tool is frozen by T09.

Fishing and crop tools are frozen by T16 and T19 respectively.

## Automatic contextual tool/action rule

T07 owns automatic contextual action selection.

The player does not manually choose chop/mine/attack/rescue/deposit buttons. The Context Director selects the correct registered action/tool from proximity, target type, priority, facing, and hysteresis.

The current owner direction preserves the standard lead's orbiting axes as a selected action profile. Apply the [T06 lead/vehicle addendum](T06/PLAYABLE_ROSTER_AND_VEHICLES.md) and [weapon-speed progression requirement](WEAPON_SPEED_PROGRESSION.md), with its [machine-readable contract](WEAPON_SPEED_PROGRESSION.json). This scoped choice supersedes earlier blanket orbiting/swiveling-removal language for that profile. Historical frozen scopes and receipts retain their original meaning; unfinished presentation, missing contact or inconsistent outcomes remain defects.

- T09 owns registered resource acquisition and polished contextual gathering presentation, including the standard-lead rotating profile where that profile performs gathering. It proves source eligibility, authoritative impacts, yields, depletion and transfer conservation; T21 retains weapon progression ownership.
- T21 owns polished combat weapon behavior and progression, including actual upgrade-driven angular speed for the eligible standard-lead rotating weapon.
- T06/T59/T60/T61 prove character-specific contact, rigging and motion compatibility.

Relevant paid weapon plots or unlocks designated as speed-upgrade tiers must grant their defined spin-speed increase when the upgrade commits. This mapping does not apply automatically to every purchased plot. Angular speed in game-time units is a separate property from weapon count, radius/range, damage and hit scheduling. Bind the applicable reference video, exact source/time windows and calibrated before/after evidence; record uncertainty and authored tuning separately. This requirement supplies no invented numeric speed tiers. Visual phase, contact/miss and exactly-once resource/damage outcomes must remain coherent across upgrades, frame rates, interruption and save/reload.

T10 supplies the existing upgrade transaction boundary; T11 supplies compatible upgrade-state presentation. T14 owns durable upgrade-state/versioning integration; T12/T13/T32/T33 retain progression, spend-blind difficulty, the World 1 route and economy responsibilities. These are existing integration responsibilities, not new dependency edges or task activation.

Midnight Man and Briar Vale retain their distinct T06 kits. Survivors retain two-handed tool interactions, all seven pets retain species-specific combos and useful specialties, and Tumbler retains explicit Launch input with its three-second volley cooldown. The rotating-weapon upgrade does not select a shared speed multiplier for those separate actions. Preserve the current 10 worlds × 50 local levels, World 1-first plan and existing Aurora, map, adaptive-display and multiple-companion requirements.

A camera or evidence trick may not be used to hide an unresolved tool/weapon presentation defect.

## Human helper and survivor rule

Core human companions and rescued survivors may gather, carry, deposit, build, repair, guard and attack when their job/capability permits it.

They must not simply replay the player animation.

Same logical action must have role-appropriate authored motion:
- player action;
- core-helper action;
- rescued-survivor action.

All share the same authoritative gameplay impact beat so animation variety cannot duplicate or desynchronize resource/damage logic.

T23 owns survivor-specific work/combat animation requirements.
T31 proves the combined population/companion system.

## Survivor hunting tools, references and rigs — forward addition (2026-11-29)

Apply the [survivor hunting tools and rigging addendum](SURVIVOR_HUNTING_TOOLS_AND_RIGGING.md) and its [acceptance contract](SURVIVOR_HUNTING_TOOLS_AND_RIGGING.json). **T23 owns survivor-specific equipment fit, rig and full hunting-animation proof.** T21 owns the selected hunting-tool/asset and meat-acquisition contracts, including target, weapon/contact, damage and drop rules; T31 later proves the combined population/job system. Each introducing owner proves its local contract without adding a backward dependency on later integration or delaying survivor rigging to the separate Character 2–4 reviews in T59–T61.

Each supported survivor body/skin must physically hold, use and stow its selected hunting tools, with appropriate two-handed use. Bind complete 360° survivor/tool references and equipped, stowed and grip/contact detail views to exact source identities; reuse prior references only for the coverage they actually establish. A proposed hunting weapon or ammunition policy remains an authored proposal until its selection is recorded. This crosslink selects neither and authorizes no new model generation or changes to frozen T05 work; a later missing shared tool follows the existing owner/change-request process.

Prove survivor-specific rig fitting, skin weights, hand/gear sockets, IK, grip closure and release, tool clearance and authoritative contact/release timing. Inspect full-body balance, shoulders/elbows/wrists, hips/knees/feet/toes, planted turns and clothing/tool/cargo clipping. Any shared skeleton or rig component still needs proof on each supported survivor; the player's orbiting axes and other leads' clips do not substitute for survivor motion.

Review the complete hunt-to-work loop: acquire and reserve a valid prey target; approach, turn and ready the tool; perform its applicable aim/draw/strike/fire/release and recovery states; prove hits, misses, interruption, cancellation and any selected reload cycle; then safely stow/secure equipment, collect and visibly carry conserved meat, return/deposit and resume useful work. Blocked reach, a lost or unreachable target, cargo/tool incompatibility, threat response and save/resume must have truthful recovery with no duplicated damage, drops or custody transfers. Tool-specific states apply only to the recorded loadout.

Before introducing this capability, the responsible owners must reconcile the actor/action/resource registries, task packets and forward gates with the selected hunt and meat contracts. The present survivor actor lacks an explicit `hunt` capability, `human_survivor_attack` remains `T23_REQUIRED`, and meat has no current resource-registry row. These gaps are not repaired by prose or static renders. Preserve the existing exact `survivor_animation_profile=T23_FREEZE_REQUIRED` early-phase deferral; do not extend it to other fields or use it to pass T23 or integrated survivor scopes. This planning update edits no registry, validator, lifecycle state or graph edge.

Mandatory C5 and the applicable action/reference critic union must review actual complete cycles and transitions at normal speed and in slow review, from the gameplay camera, meaningful additional angles and useful hand/foot/contact close-ups. Listen to applicable cues; run task-level performance and accessibility checks after fixes. Static 360° approval is separate from native mesh, rig, animation and runtime approval. Apply the current final reference floor of at least 9.9 unrounded and all stronger exact-10 gates; missing mandatory evidence blocks the corresponding approval. Preserve the weapon-speed plan, standard-lead orbit exception, distinct lead/vehicle kits, all seven pet combos, multiple useful companions and the current 10 worlds × 50 local levels, World 1-first scope.

## Animal companion rule

Assigned production tasks:
- T24 Guardian dog
- T25 Gray wolf
- T26 Fox
- T27 Owl
- T28 Male lion
- T29 White tiger
- T30 Brown bear
- T31 integrated companion jobs/population safety

All seven pets must retain a real species-specific attack and a useful specialty. Fox and owl cannot become support-only. Each needs valid target/contact damage, miss, interruption, recall, recovery and return-to-work evidence; a flag or static profile is not runtime proof.

Required attack languages:
- dog: lunge/bite/intercept;
- wolf: pursuit/pounce/bite;
- fox: dart/pounce/bite;
- owl: aerial dive/talon strike;
- lion: charge/pounce/claw/bite;
- tiger: low ambush/pounce/claw/bite;
- bear: heavy charge/swipe/bite.

Animals do not silently use human tools.

Species-appropriate work is allowed:
- dog/wolf/fox/owl may retrieve appropriate light resources;
- owl may scout/retrieve through authored aerial motion;
- lion/tiger primarily hunt/guard/attack;
- bear may heavy-haul or break approved obstacles.

T27 must separately prove owl flight, takeoff, landing, wing clearance, aerial navigation and attack motion.

## Task ownership overlay

The existing T01-T70 numbering remains unchanged. These requirements are mandatory scope overlays:

- T06: Character 1 tool/contact/motion foundation.
- T07: automatic contextual action/tool selection.
- T08: visible carrying and transfer presentation.
- T09: resource registry closure for opening resources; harvesting/tool presentation and acquisition proof for the owner-selected standard-lead rotating profile where it gathers.
- T16: fishing method/tool/animation contract.
- T19: crop harvesting method/tool/animation contract.
- T21: combat weapon system/progression; reference-calibrated upgrade-driven angular speed for the owner-selected standard-lead rotating profile; distinct human attack profiles.
- T23: survivor work, gather, guard, heal and attack animation/capability proof.
- T24-T30: species-specific companion locomotion/work/attack proof.
- T31: integrated helper/survivor/companion capability safety.
- T32: complete Level 1-10 proof that all applicable resource/tool/actor contracts work together.
- T44-T52: every new biome resource must be registered before that region can become `INTEGRATION_READY`.
- T59-T61: Characters 2-4 final tool/weapon/contact compatibility in their final rigging reviews.
- T62/T67/T70: whole-game regression verifies no resource/actor contract drift.

## Motion critic policy

C5 Motion/Rigging remains mandatory where already assigned.

This standard additionally requires C5 for T09, T16, T19, T21 and T23, and preserves mandatory C5 for all seven pet attack tasks T24–T30.

For the weapon-speed change, use the applicable C1/C2/C3/C4/C5/C6 action-review union even when an older task array omits C5. Capture full cycles and transitions at gameplay speed and in slow review, with normal-camera and useful contact/gear views. Run the current task-level performance and accessibility checks after gameplay/critic fixes. Apply the [current reference-acceptance policy](REFERENCE_ACCEPTANCE_STANDARD.md): final reference-sensitive dimensions must be at least 9.9 unrounded, stronger exact-10 gates remain intact, and every mandatory check needs current evidence.

For T44–T52, C5 is mandatory for a new actor action/animation profile and whenever the current evaluator derives a non-placeholder resource action profile from evaluated required/upstream/ready, introduced or explicitly covered resources (`regional_resource_contact`). This is a deliberately stronger forward contact/use-state review for regional geometry, even if `animation_delta=false` or a previously approved clip is reused. Reuse does not require a new clip.

## Candidate contract proof

Applicable candidates must populate `resource_actor_contract` in their candidate manifest with:

- applicable;
- validation_passed;
- exact hashes for all three registries;
- introduced resource IDs;
- resource IDs covered;
- actor keys covered;
- animation profiles covered;
- animation_delta;
- validator output path/hash.

The closure validator reruns the current authoritative evaluator against the actual manifest and current registries. A passed stored receipt cannot override a failed current check. It fails missing, stale, incomplete or inconsistent proof. Required player/helper/survivor profiles derive from evaluated resources as well as the task profile list; arbitrary/unknown coverage cannot satisfy them. Only the explicitly phase-deferred T23 survivor field may remain pending in an earlier T09 check; T23 and applicable integrations must resolve it.

## Fail-closed rules

Candidate closure fails when any of the following is true:

- a required resource remains unresolved for the task that owns its freeze;
- a new resource is introduced but is absent from the resource registry;
- an introduced resource lacks a resolved acquisition method/tool;
- an actor is allowed to attack but its required attack profile is not proven;
- a direct-gather actor lacks a valid tool/action animation profile;
- a pet uses a human-tool fallback;
- T27 lacks the required owl aerial motion set;
- the candidate claims a new animation action but omits C5 when required;
- an applicable contract hash does not match the current canonical registry.

The goal is automatic enforcement, not builder memory.

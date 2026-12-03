# HAVENLINE consolidation entrypoint

## Current world and render scope — 2026-11-28

The owner-fixed structure is **10 worlds with 50 local levels each: 500 planned level positions**. Initial release focuses on **World 1, Frozen Home Camp, local Levels 1–50**; Worlds 2–10 are later connected updates. Read the [current world plan](Docs/Production/WorldProgression/2026-11-28-10x50/CURRENT_WORLD_PLAN.md), [machine-readable contract](Docs/Production/WorldProgression/2026-11-28-10x50/WORLD_PROGRESSION_CONTRACT.json), and [T01–T80 scope delta](Docs/Production/WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) / [JSON](Docs/Production/WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.json) before older count-specific task descriptions.

Current art work focuses on missing World 1 appearance-upgrade references. Preserve selected baseline designs and resource/conveyor scale. World levels, equipment levels and appearance stages are separate; do not infer fifty asset models, new upgrade caps or numeric unlocks. The earlier 100-level outcomes are preserved inputs. New source/schema/save migration and release-gate reconciliation remain required; global UI numbering is not fixed by the internal ordinal proposal. This update changes no gameplay source, owner assignment, dependency edge, historical receipt, workflow or task-activation state.

**Latest upgrade-value direction:** upgrades must show substantial appearance changes tied to real production input/output, defense/attack or useful work gains worth purchasing. The storage house is explicitly included. Multiple pets and multiple survivors must operate simultaneously with meaningful jobs and combat roles. Preserve baseline designs and ordinary resource/conveyor unit scale; upgraded footprint, silhouette and ports may change when benefit, attainable cost and safe routes are mapped. Cosmetic reinforcement alone is insufficient. New stats, asset caps, unlock levels and numeric actor limits remain unapproved; the prior staged three-pet/two-escort policy is retained for reconciliation with a separate local workforce. See the current world contract for exact owner messages and approval limits.

## Current acceptance instruction

For new reviews, changed candidates and reapprovals, read `Docs/Production/REFERENCE_ACCEPTANCE_STANDARD.md` and use `REFERENCE_ACCEPTANCE_POLICY.json`. Reference-sensitive final dimensions must be >=9.9 unrounded; preserve all existing exact-10 visual requirements. A reference-sensitive 9.5 result is an interim checkpoint and cannot approve a task. Run the current forward gates on the exact candidate; preserve historical receipts, rejected evidence and active invalidations. This instruction authorizes no gameplay ownership change or archived-workflow activation.

For new planning and implementation, also read `Docs/Production/COMPLETENESS_STANDARD.md` and `WHOLE_GAME_COMPLETENESS.json`. All seven pets require real attacks plus useful specialties. Current selected CD decisions supersede only the older D01–D05 open behavior choices; numeric tuning and runtime evidence remain unproved.

Kaleb authorized consolidation without disrupting active work and required preservation of the build plan, all task-plan material, references and renders.

## Source and work ownership

- For gameplay continuation, use `Docs/Production/CURRENT_GAMEPLAY_SOURCE.json`: the user-selected newer Codex foundation is `trial/world-one-expansion-2026-11-26`, observed at `2f46e72e300a719f34ca9b0e9b718282a5a88ddd` (Build13 reported game source `2654f5019b7212968d28600cb071bf1c231c9030`), project `HavenlineLevel1/project.godot`, scene `res://field_opening.tscn`. Resolve its actual live head and active ownership before editing.
- `alfred/level-1-replacement` and its imported `2706cd6b0c6bfa7b4e8ad31d792a365aaf456d08` files are preserved historical checkpoints, not the default continuation target. Main has not merged the newer gameplay source.
- Resolve the current live branch head and its active ownership before modifying production work. This consolidation does not claim or reassign gameplay paths.
- Read BUILD_GAME.md and REPOSITORY_INDEX.md first for navigation. The full build plan, forward policies and historical source records remain retained with their distinct authority.
- Preserve all original task closeouts, current visual holds, reference locks, original assets and failed/rejected evidence. Do not normalize stale narrative status text into new approvals.
- The authentic plan defines T01–T70; T71–T80 remain a documented missing-source question. Never invent those tasks or renumber existing work.
- Production changes must follow the preserved task-specific instructions and current user scope. This snapshot is not a new gameplay, art, rigging, performance or release approval.

## Workflow and archive boundary

Do not activate or relocate historical workflow files automatically. Operational .github configuration remains absent on this snapshot so consolidation itself does not start inherited write-capable jobs.

Docs/RepositoryArchive is inert preservation material. Its source code, historical instruction files, workflows, task packets and alternative assets must not be treated as live overrides or active assignments. Original entrypoints are retained under SourceEntrypoints with full blob identities.

The separate history-anchor branch must never be merged into main: it intentionally retains all historical heads for recovery, not production approval.

## Validation

Before publishing a consolidation update, verify exact source-to-destination blob identity, all preserved task/reference/media coverage, operational .github absence, untouched active branches, PR base obligations and a genuinely separate review. Use an expected main SHA and normal fast-forward updates. Never force-push over concurrent work.

T03 was the final legacy task grandfathered to finish directly on
`codex/havenline-sequential-task-01`. T04 and all later runtime work use
isolated task branches.

## Forward acceptance rule

For every not-yet-approved task, PASS requires every applicable mandatory
review dimension to score **strictly greater than 9.0, unrounded**, all
applicable gates G1-G14 to pass, complete required critic coverage, and zero
unresolved mandatory defects. Target is 10/10.

No averaging, rounding, missing-area exclusion, unchanged rescoring to obtain a
desired number, invented scores, or unresolved mandatory defects. Missing,
invalid, truncated, low-confidence or incomplete required evidence blocks
approval.

## Production Architecture V3 rule

For T10+ runtime activation, do not infer readiness from dependency status
alone. Run:

`python3 tools/havenline/production/architecture_v3.py readiness Txx`

Runtime implementation may begin only when the authoritative dependency state,
canonical packet/scope, ownership claim, and V3 capability feasibility all
permit it. External/hardware prerequisites marked `UNVERIFIED`, `UNAVAILABLE`,
`DEFERRED` or `MISSING_LOCAL` are not READY.

Use `critical_path_scheduler.py plan` to choose useful safe preparation and
ready work. The scheduler is advisory; it cannot grant ownership, unlock a task,
integrate a candidate or approve production.

Use `gate_fingerprint.py` for proof-reuse decisions. A matching fingerprint may
avoid a redundant deterministic rerun only when the registered reuse class
allows it. Heavy evidence marked `rebind_with_provenance` requires a bridge
record. Physical certification, critic review, integration, post-integration
regression, closeout and release remain exact-source/fresh. A prior FAIL can
never become a PASS through reuse.

Before integrating an isolated candidate, run a non-mutating
`synthetic_merge_forecast.py` against the current integration head and validate
any affected contract in `CONTRACT_REGISTRY.json`. A clean forecast does not
replace integration-owner review or fresh post-integration regression.

C0 consults `FAILURE_INTELLIGENCE.json` before repair. Historical matches are
advisory only: current evidence must independently confirm or reject the prior
root cause. Never auto-repair merely because a failure resembles an older one.

## Production Architecture V3.1 hardening rule

Run `python3 tools/havenline/production/architecture_v31.py readiness Txx` for
T10+ work. V3.1 does not replace V3; it adds factory hardening.

- Query `flake_intelligence.py` before treating repeated pass/fail behavior as a product defect. A `FLAKY` mandatory gate still blocks approval.
- Record queue/run/gate timing in the pipeline telemetry ledger. Telemetry may optimize scheduling but may never lower quality thresholds.
- Production-critical GitHub Actions must match `CI_TOOLCHAIN_LOCK.json`. Mutable action tags are forbidden. Runner image provenance is part of environment-sensitive proof reuse.
- Approval evidence must follow `EVIDENCE_RETENTION_POLICY.json`; temporary artifact expiry may not erase durable approval provenance.
- `change_impact.py` includes runtime-observed dependency edges additively. Learned coverage may add suites but never silently remove static mandatory suites.
- Generate/read a canonical task state with `task_state_snapshot.py Txx` before rediscovering task history across chats.
- `mutation_canary.py` must remain green so validators prove they can reject deliberately bad synthetic inputs.
- If an approved task/contract is reopened, run `proof_invalidation.py` and treat affected downstream proof as stale until integration-owner disposition/revalidation.

## Production Architecture V3.2 parallel/resumable rule

For T11+ run `python3 tools/havenline/production/architecture_v32.py readiness Txx` before assignment/build work.

- Safe future work may proceed in parallel only as PREP_NOW / BUILD_WHEN_UNLOCKED preparation; it cannot integrate or claim approval early.
- PREPARED -> ASSIGNED requires exact builder/integration lineage proof: the authoritative integration/control-plane head must be an ancestor of the builder head. Use `task_graduation_gate.py Txx --target ASSIGNED --builder-head <SHA> --integration-head <SHA>`; registry metadata alone is not proof.
- For T11-T70, the integration owner must perform the actual ASSIGNED claim through `v32_assignment_claim.py`, which independently resolves the named remote builder/integration tips and records the exact assignment binding. Do not use the legacy `workstream.py claim --status ASSIGNED` path for forward V3.2 tasks.
- Governance-only drift may preserve frozen scope and prepared/runtime work, but it never waives control-plane synchronization. No runtime reset does not mean no synchronization.
- ASSIGNED -> BUILDING_ISOLATED requires the candidate to retain the recorded assignment integration binding plus `GRADUATION.json`, the early sentinel, focused tests, task workflow, execution checkpoint, timeout stage plan and critic-package preflight.
- Every active task keeps a resumable `execution_checkpoint.py` record. TIMEOUT is infrastructure evidence by default and resumes from the last completed stage on the same exact SHA.
- Use `timeout_stage_plan.py` to keep preflight, domain/matrix, regression/performance, evidence, critics, integration and closeout independently resumable.
- Three blockers on one frozen candidate trigger `blocker_family_gate.py`; stop serial symptom IDs and reconcile causal families before another build.
- Every T11+ task workflow must use `.github/workflows/havenline-v32-task-preflight.yml` as the shared control plane: `mode: preflight` before expensive build work, `mode: review` after specialist evidence is packaged, and `mode: failure` under `if: failure()` for task-local terminal failures. Do not reimplement those cross-task controls ad hoc.
- The shared control plane binds exact builder/candidate/integration SHA lineage, graduation, branch budget, proof fingerprints, synthetic-merge/contract checks, checkpoint resume state, critic-package preflight, specialist fan-out and C0 routing. Task-specific workflows still own actual gameplay sentinel/domain/performance/C1/C2/C6/C9 work.
- Applicable specialist critics fan out on one frozen SHA. Use `critic_invalidation.py` so same-SHA unaffected critics remain valid; changed source SHA still requires fresh exact-source review.
- Run rolling canaries early and maintain cumulative performance headroom. Early canaries never replace T32/T55/T58/T62/T68/T69 formal acceptance.
- Branch budget: one authoritative task branch plus at most one active bounded repair branch; prototypes are disposable.
- Every task workflow stages eligible PASS proof with `gate_result_recorder.py proposal`. CI has read-only repository authority; only the integration owner may promote a validated proposal into `GATE_RESULT_INDEX.json`.
- C0 stages unverified failure-learning proposals automatically. A lesson enters durable `FAILURE_INTELLIGENCE.json` only after verified causal repair/full regression/unchanged thresholds and explicit integration-owner promotion.
- Independent critic capacity is one queued task-level review batch enforced by `havenline-v32-independent-specialist-batch`; specialist critics inside the active batch still fan out in parallel. Never fake reviewer capacity with self-review.
- Preserve the strict >9.0 unrounded quality rule, target 10/10, zero unresolved mandatory defects. V3.2 improves throughput, never lowers quality.

## Controlled parallel-production rule

Production flow is:

DEPENDENCY GRAPH -> V3/V3.1 SCHEDULER + PREACTIVATION FEASIBILITY -> TASK PACKET ->
CLAIM DISJOINT PATHS -> BUILD ISOLATED -> CHEAP SENTINELS/SPECIALIST PREFLIGHTS ->
TEST -> PACKAGE CANDIDATE -> SYNTHETIC MERGE + CONTRACT FORECAST -> INTEGRATION
OWNER REVIEW -> RECONCILE STALE BASE -> INTEGRATE -> IMPACT REGRESSION -> FRESH
INTEGRATION EVIDENCE -> APPLICABLE CRITICS -> FIX/RETEST -> RETENTION/STATE CLOSEOUT ->
APPROVE -> UNLOCK DEPENDENTS.

Only the integration owner may integrate production candidates onto the
integration branch. A builder may reach `INTEGRATION_READY` but may never
self-declare production approval.

No two active workstreams may own the same production file/path. If a builder
needs a path owned by another workstream or marked integration-only, DO NOT
MODIFY IT. Create a structured request under
`Docs/Production/ChangeRequests/`. The integration owner resolves it.

Before integration, a stale task must reconcile against the current integration
candidate, rerun affected tests and recapture affected evidence.

## Task states

LOCKED, PREPARED, ASSIGNED, BUILDING_ISOLATED, BUILT_PENDING_DEPENDENCY,
INTEGRATION_READY, INTEGRATING, UNDER_REVIEW, FIX_REQUIRED, APPROVED, BLOCKED.

Status never advances because time passed.

## Havenline gameplay identity

Permanent gameplay language:

MOVE -> AUTO-INTERACT -> GATHER -> VISIBLY CARRY -> DELIVER -> TRANSFORM ->
RESCUE -> BUILD/UPGRADE -> EXPLORE -> DEFEND.

Permanent control philosophy:

- one primary movement joystick;
- auto collect;
- auto gather/harvest;
- auto attack;
- automatic contextual unloading/deposit;
- automatic contextual rescue/interactions;
- minimal contextual controls only when a deliberate choice genuinely requires them.

Do not evolve Havenline into button-heavy RPG combat, 4X warfare, complicated
manual inventory, mandatory multiplayer, unrestricted building, guild warfare,
free-text global chat, or an energy-wall game. Depth, scale and difficulty may
grow; control complexity should not.

## Preserve the actual project

- Active Android project: `HavenlineGodot/`, Godot 4.7.2. Unity is retired.
  No Unity install/license/runtime/build/IL2CPP path.
- Preserve original character/model identities, geometry, skinning, textures,
  saves and validated fixes. Never silently revert to older checkpoints.
- C1/C2 are selectable leads; unselected lead is helper with C3/C4.
- Unlimited logical carrying and movement/proximity gathering, fighting,
  rescue, deposit, build and repair remain required. No manual-action-button
  substitute.
- C2-C4 final rigging/final rig reviews remain T59-T61.
- Customers remain separate reusable two-male/two-female bases with persistent
  identities. Survivors and animal companions do not replace them.
- Missing authored NPCs cannot become invisible working actors or primitive
  stand-ins. Keep readiness explicit in `data/npc-catalog.json`.
- Animal companions are exactly guardian dog, gray wolf, fox, owl, male lion,
  white tiger and brown bear. No domestic cats. Legacy cat saves migrate to fox
  without losing identity/recruitment/assignment/rescue progress.
- Preserve historical progression/save contracts; record conflicts instead of
  silently rewriting distinct actions or prices.

## Both reference videos are authoritative

The recordings ending `124839` and `124510` are the observable visual/gameplay
standard, not loose inspiration. Inspect actual source pixels and motion.

Both loops remain required: fishing/food/customer service/reinvestment AND
harvesting/hunting/camp supply/weapon upgrades/defenses. Match bright sculpted
winter scenery, dense blue-white forest, warm cleared work zones, fences,
machinery, tall moving resource/cash stacks, crowds, helpers, pads and visible
paid transformations. Generic cabin/furnace clearing is not the target.
Photorealism/noise/polygon count is not automatically closer. No primitive
blockout/default/debug material may pass as finished art.

### Non-bypassable reference-style material lock

Every new or modified in-game visual material/surface treatment must match the
locked reference style at **10.0/10.0 exact fidelity**. This covers textures,
shaders, procedural/code-created materials, snow/ice/water/terrain, buildings,
props, machines, resources/stacks/money, characters/animals/hostiles, VFX and
lighting/post-processing that changes surface appearance. There is no
performance, schedule, task-scope or "close enough" waiver. Unshown objects
extend the same reference grammar; they do not authorize a new aesthetic.

Run `tools/havenline/production/reference_style_lock.py` for every candidate
with material-affecting changes. C1 becomes mandatory for such a candidate and
both `reference_fidelity` and `visual_language` must equal **10.0 exactly**
with zero style defects and complete reference-pixel evidence. Other critic,
zero-primitive, human visual-signoff, performance, gameplay, security,
persistence and device standards remain unchanged or stronger. Governance
adoption alone preserves only the immutable historical accepted SHAs listed in
`REFERENCE_STYLE_LOCK.json`; any changed/reopened source is fully subject to
the lock, and T70 must prove a full shipped-material census so legacy drift
cannot ship. See `Docs/Production/REFERENCE_STYLE_LOCK_STANDARD.md`.

## Monetization and LiveOps

No energy wall, mandatory payment, fake discounts, hidden spend-based
difficulty, or intentionally miserable F2P. Challenge Director may never
consume purchase history/VIP/spend signals. One primary premium currency.
VIP is permanent and transparent. Level 1-100 must remain realistically
completable at $0.

Launch LiveOps retains The First Thaw, weekly gameplay event, weekly sale
rotation, seasonal/holiday frameworks, server-authoritative time, automatic
validated scheduling, pre-approved event composition and remote kill switch.

Owner pledge (Kaleb Franklin, 2026-11-25): "I will not nickel and dime my
customer and player base for my own personal gain." Every monetization,
store, ad, and LiveOps decision must honor this pledge.

- No loot boxes, gacha, randomized paid rewards, or paid chance mechanics
  of any kind. Every purchase shows exactly what the player gets.
- No forced, interstitial, or mid-play ads. Ads, if used at all, are
  optional rewarded ads the player chooses to watch, with a fair reward,
  and never required to progress.
- Weekly sales and passes must show real, verifiable value. No pressure
  countdowns, guilt pop-ups, or confusing bundles that hide real prices.
- No purchase prompts aimed at children. Pricing must be clear enough for
  a parent to understand.
- If a feature would nickel and dime players, it is out of scope
  regardless of revenue.

## Game Master owner accounts

`GAME_MASTER_POLICY.json` is a mandatory forward contract for T13, T33-T37,
T41-T43, T64-T66 and T70. It does not reopen T01-T08.

- Exactly two owner slots exist. Personal Google account identifiers stay out of public source.
- T43 binds both owner slots through verified Google Sign-In and proves the exact shipping package + release-signing OAuth identity, account switching and device/reinstall recovery.
- `GAME_MASTER` is permanent, owner-only and above public max VIP while inheriting all public VIP perks at maximum.
- All approved shop SKUs are zero-cost for Game Master accounts and normal-player prices remain unchanged.
- T13 owns `GM_CHALLENGE`, which is intentionally harder but selected only from the owner role—not from VIP, purchases or spend history.
- Game Master activity is separately tagged from normal revenue/F2P/purchase-fairness evidence and normal public competitive ranking.
- Candidate manifests for applicable tasks must include the `game_master_contract` proof block defined by `CANDIDATE_MANIFEST_TEMPLATE.json`; `closure_validator.py` rejects missing/stale Game Master proofs.

## Evidence and critics

Use the task packet and `CRITIC_MATRIX.json`. Builder self-review, a second
persona, or a second prompt from the builder is NOT an independent critic.
Use a genuinely separate reviewer/model runtime when required and permitted at
$0. Record provider/model, run/session/request ID, candidate hash, exact inputs
and raw output. If no independent runtime is available, continue useful work
but leave that gate BLOCKED. Do not introduce paid critic APIs.

C6 quantitative performance review and C9 adversarial security harnesses may be
deterministic specialist gates; they still require preserved raw measurement
or attack evidence and cannot be hand-waved.

## Regression and path ownership

Run `tools/havenline/production/change_impact.py` on candidate changes, then
`regression_runner.py` for the union of universal and impacted mandatory
suites. Unknown production changes fall back to the full current mandatory
suite set. Runtime-observed dependency learning may add coverage; it cannot
automatically remove static coverage.

Run `workstream.py validate-candidate` before integration. Unauthorized
foreign/protected path modifications fail G2. A needed shared-path edit becomes
a change request rather than an opportunistic builder edit.

## Persistence, device and evidence matrices

Use `SAVE_STATE_MATRIX.json` for fresh/current/previous/interrupted/reload/
migration/rollback cases where applicable.

Use `DEVICE_LAYOUT_MATRIX.json` early for phone/tablet/foldable functional
states. Shipping remains landscape and automatically adaptive; no manual device
selector.

Use deterministic evidence capture metadata: candidate commit/hash, scene/state,
camera, renderer, resolution, build/run ID and timestamp. Visual tasks capture
front/rear/left/right/3/4/gameplay/detail/overhead/conditions/native-4K where
applicable. Motion tasks capture full real-time/slow cycles, turns, transitions,
feet/toes/knees/hands, gear, tails/wings/mane and contact/clipping states.

Approval provenance follows `EVIDENCE_RETENTION_POLICY.json`. Temporary CI
artifact expiration may not erase accepted source hashes, critic dispositions,
run identities, regeneration instructions, or persistent locators for
irreplaceable evidence.

## Performance and release

`PERFORMANCE_BUDGETS.json` protects full-game headroom. A visually excellent
task may still fail G8 when it consumes an unsustainable share of CPU/GPU/
memory/geometry/physics/animation/resource budget.

Final physical release still requires native internal width >=3840 and height
>=2160, scale 1.0, sustained >=60 FPS on representative named physical phones
AND tablets/foldables under completed-game load for at least 30 minutes, with
presentation timing, resolution and thermal evidence. Only T68/T69 certify
that. Software rendering, screenshots or engine counters do not.

Kaleb must not receive unfinished APKs or be asked to test/benchmark them.
Internal isolated-package builds may continue.

## Visible progress

Before substantial work, show an explicit commentary progress bar. Update it at
verified milestones with current stage, completed/total count, latest verified
result and next blocker/action. Do not fabricate time-based percentages or
promise unscheduled background work.

For simple status/continuity requests, do not turn progress reporting into a
retrieval loop. If the status is already answerable, answer it.

## Failure handling

Work through genuine failures: diagnose, preserve working checkpoints, change
approach when justified, fix and rerun. Do not lower thresholds to finish.
Record exact source/asset/capture hashes, tests, raw critic results, unresolved
defects and the next executable action after each cycle.

Every critic-driven repair must satisfy
`Docs/Production/ANTI_LOOP_ROOT_CAUSE_STANDARD.md`. Production defects require
causal production changes and unchanged matched-camera proof before another
critic run. Evidence-only changes cannot resolve them.

Before a repair, query `Docs/Production/FAILURE_INTELLIGENCE.json` through
`failure_intelligence.py` and give the matches to C0. A historical match is
never a diagnosis by itself; current evidence must confirm it. Record newly
verified reusable failure knowledge after closure so later tasks do not repeat
the same investigation.

If the same exact gate/test/environment alternates PASS/FAIL, consult the
persistent flake registry before changing product code. Flakiness never grants
a waiver: the mandatory gate remains blocked until a stable valid result exists.

Every retrieval/status investigation must satisfy
`Docs/Production/AGENT_EXECUTION_LOOP_GUARD.md`. Three consecutive retrievals
that add no material fact require immediate synthesis/stop; repeating equivalent
searches is prohibited.

# Weapon speed progression

Effective November 28, 2026. **Primary task: T21 — Visible hostiles, hunting and weapon progression.**

Kaleb requires the weapons to spin faster as the relevant weapon upgrades are purchased/unlocked and asks that the reference videos govern the result. This adds a required progression mechanic to the existing task plan. It is not a new task ID, a runtime implementation receipt, or an approval of the current build.

## Required behavior

The standard lead's eligible rotating-weapon profile gains **real angular speed** at each authored speed-upgrade tier. The player completes the relevant plot/unlock, receives the earned equipment benefit once, and keeps it after saving and returning. The purchase presentation must communicate the actual benefit. No new attack button is required.

Keep four separate attributes: **rotation speed, weapon count, reach and damage**. Adding more evenly spaced axes makes blades pass a target more often even when each axe keeps the same rotation speed. That visual effect alone does not satisfy this requirement. Every designated speed tier must shorten a complete revolution relative to its preceding tier in authoritative game time.

This requirement applies to designated weapon progression, not automatically to every purchased camp plot. Freeze the exact weapon-plot/tier mapping with the current World 1 route. Do not infer new prices, unlock levels, maximum speeds, tier counts or universal percentages from the recordings. Preserve the current 10 worlds × 50 local levels, World 1 first; older 100-level spacing is not the new schedule.

## What the evidence currently establishes

The [original-video audit](WeaponSpeed/2026-11-28/reference/README.md) and its [measurements](WeaponSpeed/2026-11-28/reference/measurements.json) separate direct observations, fitted apparent timing, and unresolved native tuning. Both original recordings are bound by SHA-256. Source B is the weapon-loop reference; source A is useful for the reinvestment loop and does not establish weapon angular-speed tiers.

| Evidence | Established result | Limit |
|---|---|---|
| Source B, starter sequence near 5.4–6.5 seconds | A single rotating axe; historical fitted period about 0.886 seconds in recording time | One early sequence does not define later upgrades or the native game clock. |
| Source B, first equipment pad and subsequent field sequence | A paid upgrade visibly changes the weapon configuration from one to three axes | Three identical axes repeat their combined pattern every third of a revolution; that is not a threefold increase in each axe's speed. |
| Source B, later equipment sequences within 28–40 seconds | Further radial weapon expansion is visible | Dense identical heads, occlusion, camera movement and edited footage prevent an exact native tier table from being asserted here. |
| Current selected gameplay source | A constant 0.89-second period; the current equipment receipt changes count 1→3 and radius toward 1.23 | No upgrade-driven angular-speed change is implemented at the audited commit. |

The user's requested speed increase is now a firm product requirement. **Exact native target periods remain unresolved.** Fitted recording-time estimates are reference research, not ready-to-ship constants or a mathematically measured fidelity percentage. The evidence package retains method, source timestamps, uncertainty and unresolved ranges. A future implementation may not claim “100% accurate” from these estimates or from static turnarounds.

## Placement in the task plan

| Existing task | Responsibility |
|---|---|
| **T21** | Own the speed-tier rule, rotating-weapon profile, combat/contact behavior and reference-match evidence. |
| **T09** | Verify harvesting when the same upgraded orbit contacts registered resource targets; preserve eligibility, yield, depletion, blocked contact and drop conservation. |
| **T10 / T11** | T10 owns the exact-once paid transaction. T11 supplies compatible upgrade-state presentation; its frozen camp-construction scope does not become combat ownership. |
| **T07; T06 / T59–T61** | Preserve automatic context/input, equipment attachment, actor-specific motion and contact readability. |
| **T12 / T13 / T32** | Place the designated tiers in current campaign progression and the World 1 route; reconcile difficulty without spend-based adaptation. |
| **T14; T33** | Retain earned ownership, rollback and save migration; later reconcile the complete economy. Safe persistence and economy behavior must already pass when T21 introduces the feature. |
| **T54; T55 / T56 / T58** | Review synchronized swing/impact audio by listening, accessibility, performance modes and actual device/lifecycle behavior. |
| **T62 / T63 / T67; T68 / T69 / T70** | Integrate campaign/F2P/reference regression and the later sustained-device/release evidence. |

The preserved T21 graph prerequisites are **T06, T07, T08, T09 and T13**. T21 remains in its recorded lifecycle state; this addendum does not activate it or alter graph edges. Cross-task responsibilities are not new backward dependencies on later T33 or release tasks.

## Actor scope and precedence

The newer [T06 playable-roster addendum](T06/PLAYABLE_ROSTER_AND_VEHICLES.md) explicitly preserves the standard lead's orbiting axes and survivors' two-handed tools. That named distinction and Kaleb's speed-up instruction supersede the older blanket removal of all orbiting/swiveling gather/attack presentation. Forward scope overrides, the resource standard and the current task crosswalk are reconciled accordingly. Historical frozen scopes and receipts retain their original bytes and meaning.

This is not a global action-speed multiplier. Midnight Man's throws/combos, Briar Vale's casts, the seven pet combos/specialties, survivor work/combat motion and vehicle actions keep their own contracts. In particular, Tumbler's explicit Launch input and three-second volley cooldown remain intact. Retain Aurora Light/Dark, touch-anywhere movement with a visible joystick allowed, expandable maps, automatic portrait/landscape/fold/resize fit, wildlife/day-night behavior, and current Build13 targeting/loss/recovery decisions.

## Current source and implementation requirements

This audit binds planning PR109 at `55587c587bd3f004c8abcb246c7df541729e2087`, main at `a4e643aeb563b6f9cfda8b840c0651d13326eec8`, and selected gameplay branch `trial/world-one-expansion-2026-11-26` at `fad3af0a45e94262737077ae513827b5042adb41`. The project is `HavenlineLevel1/project.godot`, with `res://field_opening.tscn`. [Source bindings](WeaponSpeed/2026-11-28/source-bindings.json) preserve exact file identities. Resolve live heads and active ownership again before implementing; main is a planning/consolidation snapshot, not the newer runtime branch.

At the audited runtime source, `weapon_orbit.gd` uses `PERIOD = 0.89` in pose, swept angular motion and turn rollover. `orbit_opening.gd` separately splits its step against `Orbit.PERIOD`. The declared `duration` variable does not drive these calculations. Updating only a visual tween, this unused variable, or one constant's consumer is insufficient.

Use one authoritative effective period/profile across pose, sweep sampling, caller substeps and turn rollover. Preserve angular phase through a mid-turn upgrade; do not clear accepted-hit guards, count a fake revolution, reset turn IDs, or create a sweep across relocation. Higher angular speed must still detect the actual visible tool's contacts. Preserve the current one-accepted-hit-per-target-per-revolution rule across all slots unless an explicit, separately reviewed combat change replaces it. Resource cooldowns and damage remain separately defined; rotation speed does not imply an identical percentage change in every output rate. Handle boundary precision and bounded long-frame/multiple-turn cases without a zero-step loop.

Use the existing committed equipment ownership boundary. In the current purchase path, `inventory_changed` synchronously commits or rolls back before `purchase_completed`; `_finish_purchase()` refuses work while persistence is blocked. Apply an idempotent profile after the committed receipt and on validated load. Restore legacy paid axes from their validated equipment receipt, including the older prerequisite path, rather than deriving ownership from current camp stage. Partial, insufficient, interrupted or failed-save payment grants no unearned speed. Repeated completion/load must not stack the benefit. Rest, death and hiding the tool do not erase earned ownership.

The [structured implementation request](ChangeRequests/T21_WEAPON_SPEED_PROGRESSION_2026-11-28.json) identifies the coupled runtime paths and required tests. It does not claim active ownership or integration approval. No production code, prices, receipts, assets or gameplay branch is changed by this planning update.

## Dependency-aware implementation sequence

| Milestone | Work and acceptance | Current state |
|---|---|---|
| **1. Freeze the reference/tier rule** | Bind original source hashes and PTS; separate count, phase, reach and apparent speed. Resolve each intended speed tier and the provenance of its target period. Label any authored tuning explicitly. | Source and requirement recorded; exact native targets unresolved. |
| **2. Implement the shared orbit clock** | One effective period drives visible pose, swept contact and turn accounting; phase stays continuous through upgrades; no skipped contacts or duplicate hits. | Not implemented by this update. |
| **3. Connect paid progression and saves** | Apply once after committed equipment purchases; preserve reload, legacy receipts, rollback, partial/interrupted payment and recovery. Make existing upgrade presentation truthful. | Implementation request prepared; runtime proof pending. |
| **4. Validate the World 1 loop** | Compare complete baseline/upgraded cycles and the purchase transition; exercise harvest/combat, tools, target boundaries, save/reload and frame-time cases. Review real normal-camera playback, useful angles/closeups and sound. | Pending exact implementation candidate. |
| **5. Critic, fix, retest and integrate** | Independent action/reference review, affected retests, task-level performance/accessibility and integration regression on the same candidate. Preserve separate owner sign-off and the ten-task cumulative test-app cadence. | Pending; no task or game approval granted. |

Place this work in T21's weapon-progression implementation **before T21's current reference/contact acceptance**, rather than deferring it to a final visual-polish pass. The existing 360° asset work can continue independently; still renders do not validate spin speed.

## Acceptance and resumption

The [machine-readable checklist](WEAPON_SPEED_PROGRESSION.json) records every required outcome and its current evidence status. At minimum, prove actual speed per designated tier; frame-rate-independent phase and continuous sweeps; exact-once transactions/hits; save/legacy/rollback behavior; harvesting and combat correctness; actor boundaries; full playback and listening; readable effects; task-level performance and accessibility.

Critic applicability is the union of task, action and reference rules. **C5 remains mandatory for T21 and affected T09**, even where an older graph omits it. Review the action with C1/C2/C3/C4/C5/C6 and other affected specialists. Apply the [current reference acceptance policy](REFERENCE_ACCEPTANCE_STANDARD.md): final reference-sensitive dimensions at least 9.9 unrounded, existing exact-10 requirements preserved, every mandatory check passed, and no averaging away defects. Missing or unreviewed evidence blocks the corresponding runtime approval. A passing documentation review only approves this bounded planning output.

**Next executable action:** resolve the reference-bound period/tier decision and live gameplay ownership, then implement the coupled period/profile change with the focused purchase/contact/save tests. The [resumable checkpoint](WeaponSpeed/2026-11-28/CHECKPOINT.json) distinguishes completed planning work from unresolved tuning and unimplemented runtime work. Do not relabel any of them as a finished playable feature.

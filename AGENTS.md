# HAVENLINE consolidation entrypoint

## Check GitHub before starting a task

Before starting or resuming any Havenline task, check GitHub for relevant changes to the task plan, the selected gameplay source and the owner's design notes and renders. Check open planning PRs alongside the current plan. Record the commit refs that apply, then start from the current scope and source.

## Task review and test cadence

Run each task’s gameplay and independent critic review under the current reference-acceptance rules. Fix mandatory findings and rerun affected checks on the exact candidate. Then run task-level performance and accessibility checks and retain the results with that candidate. Run the cumulative performance replay and produce the combined playable test app after each ten completed tasks. Record the owner’s sign-off separately.

## Survivor hunting tools and rigging — November 29, 2026

Read the [survivor hunting-tool, 360° reference and rigging plan](Docs/Production/SURVIVOR_HUNTING_TOOLS_AND_RIGGING.md) and [acceptance contract](Docs/Production/SURVIVOR_HUNTING_TOOLS_AND_RIGGING.json). T21 owns the hunting tool/action/contact contract; T23 owns survivor-specific equipment fit, rigs and full hunting/collection/carry transitions; T31 integrates multiple hunters and ordinary jobs. Require consistent eight-angle tool references, held/stowed/use-state details, actual native assets and complete independent motion review. Static 360° art is not a rig or animation approval.

The current survivor hunt reuses a forestry-axe chopping action. A dedicated bow/arrow/quiver starter kit is an authored proposal for the new work, not a previously selected or approved loadout. Resolve the kit, ammunition policy and registry/profile mappings before implementation acceptance. Preserve survivor forestry/mining actions, the standard lead's orbit and speed progression, other lead/pet/vehicle kits, current campaign scope and historical receipts. This planning update grants no task activation, production ownership change or runtime approval.

## Latest owner additions — Aurora and a living winter world

Read the [Aurora, wildlife, day/night and natural-movement plan](Docs/Production/LIVING_WORLD_UI_PLAN.md) and [30-row contract](Docs/Production/LIVING_WORLD_UI_PLAN.json) before conflicting older control/roster guidance. Aurora Light/Dark and touch-anywhere movement are selected; the latest owner correction allows a visible joystick without requiring movement to start on it. Add distinct enemy roles, nonaggressive huntable winter wildlife, different day/night populations, more aggressive night hostiles and natural animal/survivor movement. Dark UI does not set world time. Keep all seven attacking/useful pets, multiple pets/survivors and the current 10×50 World 1-first scope.

The plan binds later Build13 owner targeting, casualties/repurchase, breach/equipment replacement and five-active-minute raid warning decisions; older sanctuary/no-death/free-repair clauses cannot override them. Open casualty/economy tuning stays open. This documentation preserves task IDs, states, dependencies, current gameplay ownership and all historical evidence. Forward packet/gate reconciliation and a scoped World 1 release route remain implementation obligations; no runtime or task approval is granted.

## Current owner additions — November 28, 2026

Read the [pet combos, navigation map and automatic screen-fit requirements](Docs/Production/PET_COMBOS_MAP_DISPLAY.md) and [21-row contract](Docs/Production/PET_COMBOS_MAP_DISPLAY.json) before older orientation/count-specific directions. Every one of the seven pets needs a fitting automatic attack combo and retains its useful specialty. A minimap must expand into a useful larger map. Game/UI layout must adapt to the actual phone window, portrait and landscape, cutouts/insets and live fold/resize changes. **This owner instruction supersedes the former landscape-only restriction for new work.** Historical receipts retain their original scope.

The addendum preserves the current **10 worlds × 50 local levels**, World 1 first, and multiple useful pets/survivors. It maps the added requirements to existing tasks and records implementation/evidence as unverified. It changes no gameplay source/owner, task activation, dependency graph, assets or workflow. Existing packet/checker automation has not yet been wired to this addendum; old landscape-only checks cannot certify these features. See the addendum for exact precedence, source identities and next implementation steps.

## Weapon speed progression — November 28, 2026

Read the [weapon speed progression requirement](Docs/Production/WEAPON_SPEED_PROGRESSION.md) and [acceptance contract](Docs/Production/WEAPON_SPEED_PROGRESSION.json). T21 owns actual rotation-speed increases at the standard lead's designated paid weapon upgrades/unlocks; T09 covers shared gathering contacts, T10 the transaction, T11 compatible upgrade presentation, and T14 durable ownership. Preserve the standard lead's orbiting axes under the newer T06 exception, survivors' two-handed tools, distinct playable-lead kits, all seven pet combos and Tumbler's three-second Launch cooldown. This is a profile-specific upgrade, not a global time multiplier or an automatic bonus from every camp plot.

The reference audit separates rotation speed from added axes, reach and hit cadence. Original recording timestamps establish apparent motion only; edited/occluded footage and repeated identical axes do not establish exact native speed tiers. Numeric tier tuning, runtime implementation, actual playback/contact tests and final acceptance remain open. Keep current task IDs, lifecycle states, graph edges, active ownership and historical receipts intact.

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

# T12 non-shipping per-world local-level cadence blueprint

**Status:** PREPARATION ONLY. This is not `progression_levels_v1.json`, does not activate T12, and must not be treated as shipping progression data. Exact T10 is already approved/integrated but must still be re-verified on the activation base; T11 IDs remain provisional until T11 is approved/integrated and T12 activation reconciliation passes.

**Changelog (2026-12-04):** The shipping level count and the reserved region ladder now follow PR #152. Each world has local levels 1–50. World 1 ships those 50 records; Worlds 2–10 are later record sets. Band IDs and task owners are unchanged. Earlier global slices (1–10, 11–20, … 91–100) are historical, not current ranges. The relative ten-level role pattern is unchanged. PR #152 does not set new absolute milestone level numbers.

## Purpose

Pre-decide the structural cadence T12 must enforce so the builder does not spend activation time inventing progression rules. The blueprint defines *roles and validation expectations*, not final rewards, prices, difficulty values, region content or upstream IDs.

## Permanent cadence constraints

1. Each world has exactly 50 ordered local levels, 1–50. World 1 ships those 50 records. Worlds 2–10 are later record sets with the same local range.
2. Every level has at least one practical progression effect/unlock; counter-only filler is invalid.
3. No more than three consecutive levels may pass without a declared visible-progression hook.
4. Each ten-level band ends in a major milestone/transition hook unless an accepted design record explicitly moves that milestone within the same band.
5. Level eligibility is spend-blind: purchase history, VIP and premium-spend signals are invalid prerequisites.
6. No energy-wall prerequisite and no logical carry-capacity progression.
7. T13 owns adaptive difficulty; T12 may expose progression context to T13 but may not pre-tune Challenge Director behavior.
8. T14 owns persistence/versioning; T12 IDs must be stable and persistence-ready but T12 must not define the global save schema.
9. T32 owns World 1 (Frozen Home Camp), local levels 1–50. T44–T52 own Worlds 2–10, one world each, local levels 1–50, as later connected updates. T12 reserves progression bands and hooks only.

## Reusable ten-level role pattern

Each approximate ten-level band follows this architecture unless later accepted content requires a documented substitution that still satisfies all cadence checks:

| Relative level | Structural role | Mandatory result |
|---|---|---|
| x1 | Band entry / state establishment | Establish current region/band objective and a practical new state or route. |
| x2 | Resource / interaction expansion | Add a meaningful resource, interaction, destination, recipe-family hook or equivalent practical capability owned by the proper downstream task. |
| x3 | Visible progression | Require a visible world/camp/production/route presentation hook. |
| x4 | Loop expansion | Add a practical loop branch, automation/helper/processing hook or equivalent non-filler progression effect. |
| x5 | Mid-band capability | Add a meaningful capability/system hook; no stat-only filler. |
| x6 | Visible progression | Require a second visible improvement hook within the band. |
| x7 | Exploration / system expansion | Unlock a new route, interaction class, hazard-response hook, production destination or equivalent practical change. |
| x8 | Mastery / integration hook | Combine earlier band capabilities in a meaningful progression requirement without T13 difficulty tuning. |
| x9 | Visible pre-milestone progression | Require a visible world/system improvement and prepare the milestone transition. |
| x0 | Major milestone | Major visible/system milestone and next-band transition hook. |

This produces a default visible-progression cadence at relative levels x3, x6, x9 and x0, keeping the maximum ordinary gap at three levels while leaving downstream content owners freedom to add more visible changes.

## Reserved world bands

Local levels are 1–50 inside each world. The historical global slice is the old Level 1–100 ladder and is not the current range. PR #152 does not replace these band IDs or assign new intra-world region boundaries.

| World | Local levels | Stable preparation band ID | Shipping content owner | T12 preparation role | Historical global slice |
|---|---|---|---|---|---|
| 1 Frozen Home Camp | 1–50 | `band_opening_frozen` | T32 integrates World 1 | Define topology and hooks; do not prebuild T32 content. | 1–10 |
| 2 Forest and Lakeshore | 1–50 | `band_forest` | T44, later connected update | Reserve IDs/hooks only. | 11–20 |
| 3 Desert Canyons | 1–50 | `band_desert` | T45, later connected update | Reserve IDs/hooks only. | 21–30 |
| 4 Underwater Refuges | 1–50 | `band_underwater` | T46, later connected update | Reserve IDs/hooks only. | 31–40 |
| 5 Sky Islands | 1–50 | `band_sky` | T47, later connected update | Reserve IDs/hooks only. | 41–50 |
| 6 Volcanic Forge | 1–50 | `band_volcanic` | T48, later connected update | Reserve IDs/hooks only. | 51–60 |
| 7 Swamp Boardwalks | 1–50 | `band_swamp` | T49, later connected update | Reserve IDs/hooks only. | 61–70 |
| 8 Ruined Settlement | 1–50 | `band_ruins` | T50, later connected update | Reserve IDs/hooks only. | 71–80 |
| 9 Underground Mines | 1–50 | `band_underground` | T51, later connected update | Reserve IDs/hooks only. | 81–90 |
| 10 Alien Frontier | 1–50 | `band_alien` | T52, later connected update | Reserve IDs/hooks only. | 91–100 |

## World 1 dependency-aware hooks

The World 1 local-level architecture may eventually bind to accepted T07/T08/T10/T11 state, but preparation uses abstract hook classes only:

- `context_action_completed` — read-only result from T07/integration authority.
- `resource_delivery_completed` — authoritative delivered-resource result; never presentation stack count.
- `world_transform_completed` — accepted T10 transform/state ID after exact-once commit.
- `camp_state_completed` — accepted T11 camp-state ID after T10/T11 exact-once completion.
- `visible_progression_required` — requires a real visible result owned by the correct content/system task.
- `major_milestone_completed` — T12 progression event emitted only after its accepted prerequisites are true.

No concrete T10/T11 shipping IDs are frozen here.

## Static validator acceptance targets

A future shipping progression manifest fails if any of these are true:

- fewer or more than 50 local levels in a world's shipping set;
- missing local integer in 1–50;
- duplicate `level` or `level_id`;
- empty practical progression-effect set;\n- adjacent levels with an identical full progression-effect payload masquerading as separate progression;
- prerequisite points to a missing level;
- prerequisite graph has a cycle or an unreachable level;
- visible-progression gap exceeds three consecutive levels without a declared hook;
- any ten-level band has no major milestone hook without an explicit accepted exception record;
- purchase/VIP/premium-spend/energy fields affect eligibility;
- a progression event directly debits/grants inventory, commits a transform, spawns camp content or changes T13 difficulty;
- provisional T10/T11 hook IDs reach shipping data before activation reconciliation.

## Activation conversion rule

After T11 is approved/integrated, this blueprint is input to the T12 builder, not an output to copy blindly. The builder must reconcile exact accepted T10/T11 IDs and then generate/author shipping progression records under `HavenlineGodot/data/`. Any conflict between this preparation blueprint and accepted upstream behavior is resolved in favor of the accepted upstream contract plus the frozen T12 product requirements; unresolved conflict blocks activation rather than being guessed around.

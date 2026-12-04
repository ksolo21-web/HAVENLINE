# T13 standalone Challenge Director

This note describes the isolated logic module on `anvil/t13-challenge-director-2026-12-04`. It is not wired into the field, save game, or raid clock. `field_opening.gd` and the other live gameplay scripts do not reference it.

The 2026-11-28 scope delta re-authors T13 for fifty local levels, stronger earned defenses, and simultaneous companions, and it keeps the full five-minute raid warning. Where that row and the older T13 preparation docs disagree, the delta row is the rule for this module. Conflicts are listed in the pull request.

## Field interface

Script: `res://challenge_director.gd` (`RefCounted`, no autoload, no scene).

```
load_default() -> director
configure(policy: Dictionary) -> Dictionary
evaluate(progression: Dictionary, performance: Dictionary, context: Dictionary = {}) -> Dictionary
evaluate_gm(progression: Dictionary, performance: Dictionary, authorization: Dictionary) -> Dictionary
to_dict() -> Dictionary
from_dict(data: Dictionary) -> director
set_replay_seed(seed_value: int) -> void
canonical_json(value) -> String
whitelist() -> Dictionary
proof_flags() -> PackedStringArray
```

`context` is discarded. `evaluate` is the normal path. `evaluate_gm` is the only owner gate. A closed gate does not write saved state.

Saved state is `to_dict()` / `from_dict()`. The same progression, performance, and saved state produce the same decision. There is no wall clock and no random draw. `replay_seed` is kept on the state for a future explicit draw and does not change v1 decisions (`stochastic_selection` must be false).

## Inputs

Progression keys:

- `current_level_id` — local level 1–50, or `t12.level.N`
- `current_region_band_id`
- `completed_milestone_ids`
- `progression_intents` — `companion`, `defend`, `produce`, `raid_ready`, `rescue`
- `defense_strength` — earned defense stages, scoring bound 4
- `active_companion_count` — simultaneous companions, scoring bound 4

The companion and defense bounds are scoring bounds. They are not a deployment cap and the decision has no population-cap field.

Performance keys:

- `objective_attempts` (accepted, not scored)
- `objective_successes`, `objective_failures`, `abandonments`
- `defeats`, `downs`, `recoveries`
- `completion_time_bucket` (0–5, not a clock reading)
- `resource_objective_completions`, `rescue_objective_completions`

Any other key is ignored. Unreadable numbers become neutral defaults.

## Decision fields

`policy_version`, `policy_hash`, `policy_path`, `profile_id`, `evaluation_sequence`, `challenge_band`, `coefficients`, `raid_warning_seconds`, `distinct_attacks`, `reason_code`, `reason_codes`, `reason`, `source_region_band_id`, `accepted_intents`, `milestone_count`, `level`, `defense_influence`, `companion_influence`.

`coefficients` holds `threat_coefficient`, `hp_modifier`, `damage_modifier`, `recovery_window_seconds`, `wave_delay_multiplier`, `concurrent_emergencies`, and `attack_variety`.

`reason_code` is the primary code. `reason` is a short sentence for a later UI. `raid_warning_seconds` is 300 on every path, including the owner projection. Recovery and wave-delay coefficients are separate and are never written into the warning.

## Normal bounds

Policy file: `res://data/challenge_director_v1.json`.

- Bands 0–7. Level 1 rests at 0 and level 50 rests at 7. One evaluation moves the band by at most 1.
- Upward steps need two strong success windows and two evaluations since the previous upward step.
- Downward steps need two failure-heavy windows. One loud success or failure cannot jump the band.
- Alternating strong and weak windows do not oscillate.
- Quiet windows walk one step toward the level rest every three evaluations, still under the upward cooldown.
- Earned defense lowers the rest by at most 2 bands and eases threat inside the normal envelope.
- Normal threat stays in 0.85–1.20. Health stays in 1.00–1.05. Damage stays in 1.00–1.08.
- Recovery stays in 120–210 seconds and is always shorter than the 300 second warning.
- A rejected policy falls back to band 0, threat 0.85, and the long recovery. It does not raise difficulty.

## Owner gate

`evaluate_gm` runs only when `authorization` is exactly a server-confirmed owner play gate:

- `role_id` = `GAME_MASTER`
- `server_authorized` = true
- `mode` = `GM_PLAY`
- `gate` = `GM_CHALLENGE`

Anything else, including the same flags stuffed into progression or performance, stays on the normal path. The owner projection does not change `to_dict()`. Its threat coefficient stays in 1.25–1.60 (target multiplier 1.35, then clamped). Health stays at or below 1.10. Damage stays at or below 1.15. The warning stays 300 seconds.

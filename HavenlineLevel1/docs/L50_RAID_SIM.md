# L50 raid simulator

**model-uncalibrated, not evidence**

This standalone test model imports no game scripts or scenes to run combat. The draft preserves the archived calibration mismatch. Physical release still depends on WT-24 through WT-31 on Fold7 and Flip7 cover and inner screens.

## Run with Godot 4.7.2

    godot --headless --path HavenlineLevel1 -s res://tests/qa_l50_raid_sim.gd
    godot --headless --path HavenlineLevel1 -s res://tests/harness/l50_raid_sim_sweep.gd -- --out /tmp/havenline-l50 --calibration-only
    godot --headless --path HavenlineLevel1 -s res://tests/harness/l50_raid_sim_sweep.gd -- --out /tmp/havenline-l50
    python3 -m unittest discover -s tools/havenline/level1

The first two commands exit 1 on the archived mismatch. The second still writes a receipt. The sweep requires that receipt and verifies the fixture hashes. Only the compact suite runs in CI. The manifest matches the archived-mismatch diagnostic, while policy, flight identity, determinism, schema and identifier failures remain unexpected.

## Evidence and limitations

- The [preregistered assumptions](../tests/fixtures/l50_raid_sim/assumptions.json) record MR10–MR40 rosters, side partition, spawn and arrival schedule, approach lanes, promotion and attack order, player contact cadence and route, HP and bolt-damage derivation, availability and clock phase, muzzle provenance, pre-L50 fences and L11 anchors, gate aperture, actual east tower collision, kiln and shop-yard dimensions, earlier acquisition semantics and original hold-out RNG and orders.
- The model uses 50 ms samples and a fixed 1,389 ms service gap. The three clocks carry their phase between waves. Flight follows the original target at 13 m/s, expires at 2 s, and remains uncalibrated.
- The geometry screen reuses the supplied L50 fence and available anchor grid for earlier bands. It projects the aperture onto the nearest segment. A null margin means there is no finite witness under that interpretation. Arms that overlap the kiln plan are rejected because its height is unknown. V0 and V1 share the base configuration, with geometry as the principal V1 comparison.
- The seed panel runs 48 independent poor-contact draws for each of 39 tickets at each of three seed labels. Each draw uses the local PRNG in V0 with assumed-clear at-shot help and the identical-seed control. The original hold-out is missing.
- R10 aliases C01. Recovered MR10/MR20 orders that contain north are forced synthetic inputs. The overdue chain uses L50 geometry and starting state throughout.
- A breach ends a run after all same-tick strikes and records overshoot. South comparisons pair help-on and help-off, holding the final HP after either run ends. The strike comparison uses the union of South-strike ticks. Reported time for a breach is time to failure.
- The runtime drift report lists the native tower, targeting, damage, gate HP, roster, warning, repair and placement differences. See [the calibration log](../tests/fixtures/l50_raid_sim/calibration_log.md) and [the archived comparisons](../tests/fixtures/l50_raid_sim/calibration_report.md).

"""Read-only geometric reach diagnostic from already measured frozen v05 joints."""
from pathlib import Path
import hashlib
import json
import math

HERE = Path(__file__).resolve().parent
data_path = HERE / "run-kinematics.json"
data = json.loads(data_path.read_text())
expected = "52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838"
assert data["candidate_sha256"] == expected
reserve = .001
rows = []
for row in data["kinematic_rows"]:
    sides = {}
    for side in ["L", "R"]:
        s = row["sides"][side]
        hip, ankle = s["hip"], s["ankle"]
        length = s["upper_segment_length_m"] + s["lower_segment_length_m"]
        dx, dz = hip[0] - ankle[0], hip[2] - ankle[2]
        h2 = dx * dx + dz * dz
        reserve_reach = length - reserve
        assert h2 < reserve_reach * reserve_reach
        maximum_hip_y = ankle[1] + math.sqrt(reserve_reach * reserve_reach - h2)
        sides[side] = {
            "maximum_upward_hip_delta_m": maximum_hip_y - hip[1],
            "horizontal_hip_ankle_distance_m": math.sqrt(h2),
            "current_knee_flexion_deg": s["knee_flexion_deg"],
            "stance_intent": s["stance_intent"],
        }
    rows.append({"time_s": row["time_s"], "cycle_phase": row["cycle_phase"],
                 "sides": sides,
                 "both_legs_maximum_upward_hip_delta_m": min(
                     sides[s]["maximum_upward_hip_delta_m"] for s in sides)})

unique = rows[:-1]
minimum = min(unique, key=lambda r: r["both_legs_maximum_upward_hip_delta_m"])
maximum = max(unique, key=lambda r: r["both_legs_maximum_upward_hip_delta_m"])
selected_times = [0., .079166667, .158333336, .2, .241666670, .320833338,
                  .375000006, .4, .558333342, .6, .775000012]
selected = [min(unique, key=lambda r: abs(r["time_s"] - t)) for t in selected_times]

counterfactual = []
for t, side in [(.158333336, "L"), (.558333342, "R")]:
    row = min(data["kinematic_rows"], key=lambda r: abs(r["time_s"] - t))
    s = row["sides"][side]
    hip, ankle = s["hip"], s["ankle"]
    a, b = s["upper_segment_length_m"], s["lower_segment_length_m"]
    examples = []
    for rise in [.03, .05]:
        distance2 = sum((hip[k] + (rise if k == 1 else 0.) - ankle[k])**2
                        for k in range(3))
        cosine = (distance2 - a*a - b*b)/(2*a*b)
        assert -1. <= cosine <= 1.
        examples.append({"hypothetical_hip_rise_m": rise,
                         "resulting_knee_flexion_deg": math.degrees(math.acos(cosine))})
    counterfactual.append({"time_s": row["time_s"], "side": side,
                           "current_knee_flexion_deg": s["knee_flexion_deg"],
                           "fixed_ankle_examples": examples})

record = {
    "candidate_sha256": expected,
    "kinematics_input_sha256": hashlib.sha256(data_path.read_bytes()).hexdigest(),
    "scope": "Read-only, per-pose geometric reach bound. No animation, rig or skin changed.",
    "formula": "ankleY + sqrt((thighLength+shinLength-reserve)^2 - horizontalHipAnkleDistance^2) - hipY",
    "reserve_m": reserve,
    "assumptions": ["Current exported segment lengths, fixed ankle goals and hip X/Z.",
                    "Common vertical hip rise only; take the smaller per-leg limit.",
                    "The bound is geometric reach, not a recommended rise or proof of plausible motion, surface clearance, balance or foot locking.",
                    "Counterfactual knee angles use the two-link cosine law; they are not rendered or approved motion."],
    "sample_count": len(rows), "minimum_both_leg_headroom": minimum,
    "maximum_both_leg_headroom": maximum,
    "selected_phase_bounds": selected, "counterfactual_midstance_examples": counterfactual,
    "rows": rows,
}
(HERE / "run-reach-envelope.json").write_text(json.dumps(record, indent=2) + "\n")
print(json.dumps({k: record[k] for k in ["minimum_both_leg_headroom", "maximum_both_leg_headroom", "counterfactual_midstance_examples"]}, indent=2))

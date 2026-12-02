import hashlib, json, math, sys
from pathlib import Path

source = Path(sys.argv[1]).resolve()
pins = {"economy_sim.py": "386eee64a9b4df3d848c649bc13081a7e21479bda8d7f14ef93f47f128d5325e",
        "economy_w1.json": "9b20e1a819012d1c301ac522fb6811d9a354b4fb84588ef735f59d1946885b8a"}
for name, digest in pins.items():
    assert hashlib.sha256((source / name).read_bytes()).hexdigest() == digest, name
sys.path.insert(0, str(source))
from economy_sim import Model, Run

class CookerGuard(Run):
    """Test-only gate on the isolated cooker fixture, not a shared resource filter."""
    def station_rates(self):
        rates = super().station_rates()
        # No smokehouse or workshop is built in this fixture. Other meat producers
        # must be attributed by station before applying a general guard.
        assert not self.built
        if "cooker" not in self.owned or "cooker" in self.destroyed:
            rates.pop("meat", None)
        return rates

model = Model(json.loads((source / "economy_w1.json").read_text()))
rows = {}
for run_type in (Run, CookerGuard):
    for case in ("L10 intact", "L11 unowned", "L11 intact", "L11 destroyed", "L11 short on rebuy", "L11 bought again", "L11 bought after return"):
        r = run_type(model, 271811, deterministic=True, persona={"sessions": [(0, 20), (10, 20), (20, 20)], "dailies": [0]})
        r.level = 10 if case.startswith("L10") else 11
        r.owned = set() if "unowned" in case else {"cooker"}
        if any(x in case for x in ("destroyed", "rebuy", "bought")):
            result = r.apply_damage(0, True, model.state_at(r.level))
            assert result["rebuys"] == [("cooker", {"wood": 12, "stone": 8})]
            r.repair_queue.append(("cooker", result["rebuys"][0][1], True))
            if case == "L11 short on rebuy":
                r.stock.update(wood=11, stone=8)
                assert not r.pay_repairs() and r.stock["wood"] == 11 and "cooker" in r.destroyed
            if case == "L11 bought again":
                r.stock.update(wood=12, stone=8)
                assert r.pay_repairs() and not r.pay_repairs() and r.stock["wood"] == r.stock["stone"] == 0
                assert "cooker" not in r.destroyed
        r.stock["meat"] = 5
        r.refresh()
        r.go_away()
        credit = r.stock["meat"] - 5
        expected = 0.0 if case.startswith("L10") else 79.2
        if run_type is CookerGuard and case not in ("L11 intact", "L11 bought again"):
            expected = 0.0
        assert math.isclose(credit, expected, abs_tol=1e-9), (case, credit)
        observation = [round(credit, 3)]
        if case == "L11 bought after return":
            r.stock.update(wood=12, stone=8)
            pre = r.stock["meat"]
            assert r.pay_repairs() and not r.pay_repairs()
            assert r.stock["meat"] == pre
            r.refresh()
            r.go_away()
            assert math.isclose(r.stock["meat"] - pre, 79.2)
            observation.append(round(r.stock["meat"] - pre, 3))
        rows.setdefault(case, {})[run_type.__name__] = observation
print(json.dumps(rows, indent=2))
print("RESULT: PASS (14 scenario runs; published model and fixture-only guard)")

"""Publish the frozen T85 bills, deliveries and unlocks without the simulation traces."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "Data/levels/world1_l11_l50.json"
TARGET = ROOT / "HavenlineLevel1/levels/data/world1_l11_l50.json"


def build():
    source = json.loads(SOURCE.read_text())
    levels = source["levels"]
    assert [row["local_level"] for row in levels] == list(range(11, 51))
    output = {key: source["rules"][key] for key in ("recipes", "offline_production", "daily_goals")}
    output["levels"] = []
    for row in levels:
        required = row["exit_requires"]
        ids = [item["id"] for item in row["items"]]
        assert ids == required["paid_level_items"] and len(set(ids)) == len(ids)
        assert len(row["order_sizes_frozen"]) == required["fulfilled_eligible_demands"] == row["customer_demands"]
        totals = {}
        for item in row["items"]:
            for name, amount in item["bill"].items():
                assert isinstance(amount, int) and amount > 0
                totals[name] = totals.get(name, 0) + amount
        assert totals == {k: v for k, v in row["bill_bundles"].items() if v}
        data = {k: row[k] for k in (
            "world_id", "local_level", "campaign_ordinal", "goal", "customer_demands",
            "order_sizes_frozen", "demand_arrival_s", "demand_types", "start_state",
            "end_state", "raid", "minutes", "truck_gather_multiplier", "hand_bundles_per_min")}
        data["items"] = [{k: v for k, v in item.items() if k != "source"} for item in row["items"]]
        data["effects"] = {item["id"]: item["effect"] for item in row["new_content"]}
        output["levels"].append(data)
    return json.dumps(output, ensure_ascii=False, separators=(",", ":")).replace('},{"world_id":', '},\n{"world_id":') + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    if parser.parse_args().check:
        if TARGET.read_text() != build():
            raise SystemExit("Runtime campaign differs from the T85 source")
    else:
        TARGET.write_text(build())

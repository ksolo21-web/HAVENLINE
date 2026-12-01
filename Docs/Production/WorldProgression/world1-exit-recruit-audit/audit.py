"""Read-only audit of two pinned World 1 tables. No game/loader logic."""
import argparse
import hashlib
import json
from pathlib import Path


def load(path):
    raw = path.read_bytes()
    return json.loads(raw), hashlib.sha256(raw).hexdigest()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("data", type=Path, help="Directory containing both pinned level JSON files")
    a = p.parse_args()
    first, h1 = load(a.data / "world1_l01_l10.json")
    late, h2 = load(a.data / "world1_l11_l50.json")
    levels = first["levels"] + late["levels"]
    assert [r["local_level"] for r in levels] == list(range(1, 51))
    explicit = [r["local_level"] for r in levels if isinstance(r.get("exit_requires"), dict)]
    assert explicit == [1, 50]
    missing = [r["local_level"] for r in levels if r["local_level"] not in explicit]
    assert missing == list(range(2, 50))
    last = levels[-1]
    assert last["exit_requires"] == {
        "prior_level_complete": "W1-L49",
        "paid_level_items": [i["id"] for i in last["items"]],
        "fulfilled_eligible_demands": 18,
    }
    assert len(last["order_sizes_frozen"]) == 18
    assert sum(last["order_sizes_frozen"]) == 98
    old = levels[-2]
    assert old["customer_demands"] == 18
    common = {
        "check": "Prior-level customer fulfillment does not count against a new level's demands",
        "setup": "L49 fully complete with 18 fulfilled demands, L50's four item receipts committed, L50 has fulfilled no demands",
        "expectation": "No World 1 milestone until all 18 eligible L50 demands are fulfilled. At 18, record the milestone once and keep World 2 travel locked.",
        "status": "proposed loader evidence; not executed",
    }
    recruits = []
    for row in levels:
        items = [i for i in row["items"] if i["id"] == "survivor_recruit"]
        if not items:
            continue
        assert len(items) == 1
        assert items[0]["bill"] == {"wood": 8}
        before, after = [row[key]["survivors"] for key in ("start_state", "end_state")]
        assert after == before + 1
        recruits.append({"level": row["local_level"], "offer": items[0]["id"], "wood": 8, "roster_before": before, "roster_after": after})
    assert [r["level"] for r in recruits] == [6, 14, 22, 30, 38]
    assert [r["roster_after"] for r in recruits] == [2, 3, 4, 5, 6]
    print(json.dumps({
        "scope": "exact draft data only; no runtime, economy or test approval",
        "sha256_l01_l10": h1, "sha256_l11_l50": h2,
        "structured_exit_levels": explicit,
        "levels_without_structured_exit": missing,
        "reused_recruit_offer": recruits,
        "l49_to_l50_customer_reset_fixture": common,
    }, indent=2))


if __name__ == "__main__":
    main()

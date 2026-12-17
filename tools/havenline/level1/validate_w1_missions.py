"""Fail closed on a changed World 1 reward contract. No gateway is used."""
import json
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[3] / "HavenlineLevel1"


def validate(data, source):
    def require(ok, message):
        if not ok:
            raise ValueError(message)

    def gems(rewards, lane):
        total = 0
        for item in rewards:
            qty = item["qty"]
            require(type(qty) is int and qty > 0, f"Invalid amount in {lane}")
            kind = item["kind"]
            require(kind in {"gems", "renown", "journal", "title", "profile_badge",
                             "decor", "cosmetic", "skip_token", "pet", "pet_token",
                             "field_guide", "chapter_chest"}, f"Invalid reward in {lane}")
            if kind == "skip_token":
                require(item["minutes"] in data["token_minutes"], "Unknown token length")
            if kind == "pet":
                require((lane, item["id"]) in {("L3", "pet_dog"), ("L7", "pet_owl")},
                        "Pet outside its cache")
            if kind == "gems":
                total += qty
        return total

    require(data["cap"] == 125 and data["calendar"] == 30, "World 1 cap or calendar changed")
    require(set(data["levels"]) == set(source["levels"]), "Incomplete level table")
    ends = [c["end"] for c in data["chapters"]]
    require(ends == [10, 20, 30, 40, 50], "Chapter boundary changed")
    totals = {"chapters": 0, "nodes": 0, "calendar": data["calendar"]}
    for number, row in data["levels"].items():
        require(all(row[k] == v for k, v in source["levels"][number].items()),
                f"Level {number} differs from the grant contract")
        amount = gems(row["grants"], "L" + number)
        require(amount == (3 if int(number) in ends else 0), "Invalid level Gems")
        totals["chapters"] += amount
    for section in ("sets", "firsts"):
        for group in data[section].values():
            require(gems(group["rewards"], section) == 0, f"Gems in {section}")
    require(len(data["nodes"]) == 30, "Incomplete Renown track")
    require([row["at"] for row in data["nodes"]] == [
        8, 20, 35, 50, 70, 95, 120, 150, 185, 220, 260, 300, 350, 400, 450,
        500, 560, 620, 680, 740, 800, 870, 940, 1010, 1080, 1150, 1250, 1400, 1550, 1700
    ], "Renown track differs from Compass §6")
    for i, node in enumerate(data["nodes"], 1):
        quantity = gems(node["rewards"], "Renown")
        require(quantity == (5 if i % 10 == 0 else 0), "Invalid Renown Gems")
        totals["nodes"] += quantity
    tiers = data["tiers"]
    require(len(tiers) == 5, "Missing ladder tier")
    require(len(data["ladders"]) == 14, "Missing ladder")
    require([gems(t, "ladder") for t in tiers] == [0, 0, 0, 0, 2], "Invalid tier Gems")
    for ladder in data["ladders"].values():
        steps = ladder["steps"]
        require(len(steps) == 5 and sorted(set(steps)) == steps and steps[0] > 0,
                "Invalid thresholds")
    reserve = data["reserved_ladders"]
    require(reserve == dict.fromkeys(("Hands and Belts", "Regular", "Frontier", "Open Road"), 2)
            and sum(reserve.values()) == data["future_ladder_reserve"]
            and set(reserve) <= {row["name"] for row in data["ladders"].values()},
            "Future ladder Gems must stay reserved")
    totals["ladders"] = (sum(gems(tier, "ladder") for tier in tiers) * (len(data["ladders"]) - len(reserve))
                          + data["future_ladder_reserve"])
    weekly = data["weekly"]
    require(len(weekly["cards"]) == 3 and weekly["weeks"] == 17, "Weekly limit changed")
    require(not gems(weekly["rewards"], "card"), "Gems outside weekly cache")
    totals["weekly"] = gems(weekly["cache"], "cache") * weekly["weeks"]
    require(sum(totals.values()) <= data["cap"], "World 1 exceeds 125 free Gems")
    require(totals["ladders"] == 28 and totals["weekly"] == 34, "Lane allocation changed")
    return totals


if __name__ == "__main__":
    catalog = json.loads((PROJECT / "data/missions/w1_missions.json").read_text())
    contract = json.loads((PROJECT / "tests/data/w1_level_complete_grants.json").read_text())
    result = validate(catalog, contract)
    print(result, "total", sum(result.values()), "headroom", catalog["cap"] - sum(result.values()))

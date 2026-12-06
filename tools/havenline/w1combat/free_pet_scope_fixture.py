"""World 1 Lane B free-pet entitlement seam: isolated fixture, never game import."""
import argparse
from copy import deepcopy
import hashlib
import json
from pathlib import Path

PIN = "83d035bf3581522abc495dd26e98625044c23e1f442a9f6cf09cd1ecf7973b48"
NO_EFFECT = {"pet": None, "owl_notice_candidate": False, "runtime_admitted": False}
FIELDS = {"verified_test_snapshot", "world", "level_completed",
          "chest_claim_keys", "equipped_pet", "active_session"}


def authored_pets(pack):
    raw = (pack / "rewards_chapters.json").read_bytes()
    if hashlib.sha256(raw).hexdigest() != PIN:
        raise ValueError("chapter provenance mismatch")
    data = json.loads(raw)
    if data["status"] != "DRAFT_NOT_DEPLOYED":
        raise ValueError("unexpected source state")
    pets = {item["pet_id"]: (row["completion_level"], row["chest_claim_key"])
            for row in data["chapters"] for item in row["chest_rewards"]
            if item["kind"] == "pet_entitlement"}
    claim_levels = {row["chest_claim_key"]: row["completion_level"] for row in data["chapters"]}
    return pets, claim_levels


def _project(snapshot, pets, claim_levels):
    """Model a sanitized snapshot using config from authored_pets(), not live authority."""
    if (type(snapshot) is not dict or set(snapshot) != FIELDS
            or snapshot["verified_test_snapshot"] is not True
            or type(snapshot["world"]) is not str or snapshot["world"] != "world_01"
            or type(snapshot["level_completed"]) is not int
            or not 0 <= snapshot["level_completed"] <= 50
            or type(snapshot["active_session"]) is not bool
            or type(snapshot["chest_claim_keys"]) is not list
            or len(snapshot["chest_claim_keys"]) > len(claim_levels)
            or any(type(k) is not str for k in snapshot["chest_claim_keys"])):
        return dict(NO_EFFECT)
    claims = snapshot["chest_claim_keys"]
    pet = snapshot["equipped_pet"]
    if (type(pet) is not str or pet not in pets
            or len(claims) != len(set(claims))
            or any(k not in claim_levels or claim_levels[k] > snapshot["level_completed"] for k in claims)
            or not snapshot["active_session"]):
        return dict(NO_EFFECT)
    level, claim = pets[pet]
    if snapshot["level_completed"] < level or claim not in claims:
        return dict(NO_EFFECT)
    return {"pet": pet, "owl_notice_candidate": pet == "owl", "runtime_admitted": False}


def verify(pack):
    pets, claim_levels = authored_pets(pack)

    def evaluate(snapshot):
        return _project(snapshot, pets, claim_levels)
    count = 0

    def eq(got, expect, label):
        nonlocal count
        count += 1
        if got != expect:
            raise AssertionError((label, got, expect))

    eq(pets, {"guardian_dog": (10, "w1_chest_L10"), "owl": (30, "w1_chest_L30")},
       "exact pets and chapter sources; L20 coat does not grant a dog")
    dog = {"verified_test_snapshot": True, "world": "world_01", "level_completed": 10,
           "chest_claim_keys": ["w1_chest_L10"], "equipped_pet": "guardian_dog",
           "active_session": True}
    owl = dict(dog, level_completed=30, chest_claim_keys=["w1_chest_L30"], equipped_pet="owl")
    dog_effect = dict(NO_EFFECT, pet="guardian_dog")
    owl_effect = dict(NO_EFFECT, pet="owl", owl_notice_candidate=True)
    for row, expected in ((dog, dog_effect), (owl, owl_effect)):
        before = deepcopy(row)
        eq(evaluate(row), expected, "eligible projection")
        eq(evaluate(json.loads(json.dumps(row))), expected, "cold-equivalent projection")
        eq(row, before, "proposal cannot alter claim, stats, or progression")
        for patch in ({"verified_test_snapshot": False}, {"verified_test_snapshot": 1},
                      {"world": "world_02"}, {"world": True}, {"level_completed": row["level_completed"] - 1},
                      {"level_completed": True}, {"level_completed": 51},
                      {"chest_claim_keys": []}, {"chest_claim_keys": [row["chest_claim_keys"][0]] * 6}, {"chest_claim_keys": [row["chest_claim_keys"][0]] * 2},
                      {"chest_claim_keys": [row["chest_claim_keys"][0], "w1_chest_L50"]},
                      {"chest_claim_keys": [row["chest_claim_keys"][0], "not_a_chest"]},
                      {"active_session": False}, {"active_session": 1},
                      {"equipped_pet": None}, {"wallet": 50}, {"raid_won": True}):
            eq(evaluate(dict(row, **patch)), NO_EFFECT, str(patch))
    eq(evaluate(dict(dog, level_completed=20, chest_claim_keys=["w1_chest_L20"])),
       NO_EFFECT, "a coat is not ownership")
    eq(evaluate(dict(owl, chest_claim_keys=["w1_chest_L10"])),
       NO_EFFECT, "dog receipt cannot activate owl")
    eq(evaluate(dict(owl, equipped_pet="premium_owl")), NO_EFFECT, "no unapproved paid alias")
    eq(evaluate(dict(owl, chest_claim_keys=["w1_chest_L10", "w1_chest_L30"])),
       owl_effect, "only equipped eligible owl contributes")
    eq(evaluate(dict(dog, level_completed=30, chest_claim_keys=["w1_chest_L10", "w1_chest_L30"])),
       dog_effect, "owning an unequipped owl cannot contribute")
    eq(evaluate({k: v for k, v in dog.items() if k != "active_session"}),
       NO_EFFECT, "incomplete snapshot")
    print(f"PASS: {count}/{count} offline free-pet scope checks; no game behavior activated")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pack", type=Path)
    verify(parser.parse_args().pack)

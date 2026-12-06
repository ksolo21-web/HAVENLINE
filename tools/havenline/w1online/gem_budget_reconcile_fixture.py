"""Read-only rehearsal of the approved earned Gem budget across reward views."""
import csv
from collections import Counter
import hashlib
import io
import json
from pathlib import Path
import sys

PINS = {
    "gem_ledger_budget.csv": "b57807e63f4298d0dd64be33ff237640b5c50ce5bcc97245ed9628fbcd6c61dc",
    "rewards_level_caches_l01_l50.csv": "b6fbc2ac0b27a4a3fb14816b398680170821aea82026dd4ff155020e2ee3a5a0",
    "rewards_chapters.json": "83d035bf3581522abc495dd26e98625044c23e1f442a9f6cf09cd1ecf7973b48",
    "starter-pack-proposal.json": "6053b1715e64728454cc99026f447ce40d52a3aed82c5621f864a51e3367de97",
}
CAP = 125


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def verify(root):
    docs = {}
    for name, expected in PINS.items():
        payload = (root / name).read_bytes()
        require(hashlib.sha256(payload).hexdigest() == expected, f"wrong pinned file: {name}")
        docs[name] = payload.decode()
    rows = csv.DictReader(io.StringIO(docs["gem_ledger_budget.csv"]))
    totals, grants, chests = Counter(), {}, {}
    running = 0
    for row in rows:
        key, source, amount = row["grant_key"], row["source"], int(row["gems"])
        require(key and key not in grants and amount > 0 and row["ledger_class"] == "free", "bad grant")
        grants[key] = amount
        totals[source] += amount
        running += amount
        require(int(row["running_catalog_sum"]) == running and int(row["remaining_at_cap"]) == CAP - running
                and int(row["world1_lifetime_cap"]) == CAP, "budget rollup differs")
        if source == "chapter_chest":
            chests[key] = (int(row["level"]), amount)

    cache = {}
    for row in csv.DictReader(io.StringIO(docs["rewards_level_caches_l01_l50.csv"])):
        require(row["reward_required_for_exit"] == "NO", "reward became a progression gate")
        gems = [v["amount"] for v in json.loads(row["rewards_json"]) if v["kind"] == "free_gems"]
        if gems:
            key = row["claim_key"]
            require(key not in cache and len(gems) == 1, "duplicate Gem view")
            cache[key] = (int(row["level"]), gems[0])
    chapters = {}
    for row in json.loads(docs["rewards_chapters.json"])["chapters"]:
        key = row["chest_claim_key"]
        gems = [v["amount"] for v in row["chest_rewards"] if v["kind"] == "free_gems"]
        require(key not in chapters and len(gems) == 1 and row["siege_night"]["free_gems"] == 0,
                "chest duplicated or Siege introduced Gems")
        chapters[key] = (row["completion_level"], gems[0])
    require(cache == chests == chapters, "Gem grant identity differs across views")

    pack = json.loads(docs["starter-pack-proposal.json"])
    require(pack["enabled"] is False and pack["billing_mode"] == "stub_0usd"
            and pack["bonus"]["gems"] == 16 and pack["bonus"]["gem_classification"] == "paid"
            and pack["grant_once_key"] not in grants, "disabled offer mixed into earn-only grants")
    require(len(grants) == 51 and totals == {"calendar": 30, "weekly_cache": 34, "ladder": 28,
            "chapter_chest": 15, "renown": 15} and running == 122 < CAP, "approved grant budget differs")
    require(running + sum(v[1] for v in cache.values()) == 137 > CAP,
            "duplicate view sensitivity check failed")
    print("PASS: 51 grant keys / 122 designed earned Gems; three unallocated under cap 125.")
    print("Five chapter-chest grants appear in both views but count once (15 Gems, not 30).")
    print("Disabled First Hearth's 16 paid-class Gems remain separate; no claims or billing.")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: gem_budget_reconcile_fixture.py APPROVED_DATA_PACK_DIRECTORY")
    verify(Path(sys.argv[1]))

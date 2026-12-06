"""Compare the two reviewed fictional raid inputs; do not instantiate any raids."""
import csv
from collections import Counter
from decimal import Decimal
import hashlib
import io
import json
from pathlib import Path
import sys

from combat_lab import load_source

LEVEL_SHA = "0bda18b396ebb14fdbef72c3a59131f7ac4e81c1a3aa395575329d1fb998a544"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def verify(pack):
    source = load_source(pack)
    raw = (pack / "world1_l11_l50.patched.json").read_bytes()
    require(hashlib.sha256(raw).hexdigest() == LEVEL_SHA, "different authored level payload")
    levels = json.loads(raw, parse_float=Decimal)["levels"]
    table = {int(row["level"]): row for row in
             csv.DictReader(io.StringIO((pack / "spawn_tables_l01_l50.csv").read_text()))}
    require([v["campaign_ordinal"] for v in levels] == list(range(11, 51)), "late-level coverage")
    checks = 0
    for row in levels:
        n, raid = row["campaign_ordinal"], row["raid"]
        parsed = source.spawn[n - 1]
        special = raid.get("milestone", {})
        alternate = json.loads(table[n]["swaps_json"], parse_float=Decimal)
        lhs = [(v["from"], v["to"], v["max_replacements"], Decimal(str(v["p"])))
               for v in raid.get("swap", [])]
        rhs = [(v["from_id"], v["to_id"], v["max_replacements"], Decimal(str(v["p"])))
               for v in alternate]
        compared = (
            (Counter(raid["mix"]), dict(parsed.normal), "ordinary roster"),
            (special.get("id", ""), parsed.milestone, "milestone ID"),
            (Counter(special.get("mix", [])), dict(parsed.milestone_mix), "milestone roster"),
            (tuple(row["field"].get("intro", [])), parsed.field_intros, "field introductions"),
            (tuple(raid["sides_open"]), parsed.side_candidates, "side candidates"),
            ((raid["p_two_side"], raid["p_three_side"]), (parsed.p2, parsed.p3), "side weights"),
            (lhs, rhs, "swaps"),
        )
        for got, wanted, description in compared:
            require(got == wanted, f"L{n}: {description} mismatch")
            checks += 1
    require(source.spawn[9].normal_status == "ASSUMPTION_NONSHIPPING", "L10 hold changed")
    print(f"PASS: {checks} authoring joins across L11–L50; L10 normal roster stays nonshipping.")
    print("Parity only: no encounter initiation, pathing, assets or runtime gate validation.")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: raid_authoring_join_fixture.py APPROVED_DATA_PACK_DIRECTORY")
    verify(Path(sys.argv[1]))

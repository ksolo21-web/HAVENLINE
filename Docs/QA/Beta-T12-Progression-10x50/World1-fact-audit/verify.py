"""Check audit traceability, never report campaign completion."""
import csv
import re
import sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
CLASSES = {"NATIVE_SLICE", "PARTIAL", "UNRESOLVED", "NEEDS_SYSTEM"}
HOOK = re.compile(r"(field_\w+\.gd)::(\w+)")
FIELDS = ("draft_id", "evidence_class", "authoritative_fact_to_require",
          "pinned_source_or_prior_witness", "remaining_proof_or_gap")

def load(path):
    with path.open(newline="") as handle:
        return list(csv.DictReader(handle, delimiter="|"))

def verify(rows, draft_ids, source):
    ids = [r["draft_id"] for r in rows]
    if len(ids) != 50 or len(set(ids)) != 50 or set(ids) != draft_ids:
        raise ValueError("missing, duplicate, or unexpected draft IDs")
    hooked = 0
    for row in rows:
        if tuple(row) != FIELDS or not all(row.get(key, "").strip() for key in FIELDS):
            raise ValueError("invalid audit shape")
        if row["evidence_class"] not in CLASSES:
            raise ValueError("unknown evidence class")
        hooks = HOOK.findall(row["pinned_source_or_prior_witness"])
        if row["evidence_class"] == "NATIVE_SLICE" and not hooks:
            raise ValueError("native claim has no source hook")
        for file, sym in hooks:
            if not re.search(rf"\b(?:func|const)\s+{re.escape(sym)}\b", (source / file).read_text()):
                raise ValueError(f"missing source hook {file}::{sym}")
            hooked += 1
    return dict(sorted(Counter(row["evidence_class"] for row in rows).items())), hooked

if __name__ == "__main__":
    source = Path(sys.argv[1])
    count, hooked = verify(load(HERE / "facts.psv"),
                           {r["draft_row"] for r in load(HERE.parent / "world1-proposed-sequence.psv")},
                           source)
    print(f"50 audited draft IDs, {hooked} checked source references: {count}")

"""Planning-only World 1 order audit; row IDs refer to the original draft."""
import csv
from pathlib import Path

# Pinned prospective cec9ec8. See WORLD1-SEQUENCE-REVIEW.md for witnesses.
EDGES = (
    (1, 3), (3, 4), (4, 2), (4, 5), (5, 12), (4, 9), (5, 9),
    (12, 9), (9, 8), (9, 6), (8, 6), (8, 10), (12, 13), (8, 13),
    (12, 16), (9, 16), (16, 17), (4, 7),
)
OPENING = (1, 3, 4, 2, 5, 7, 12, 9, 8, 6, 10, 11, 13, 14, 15, 16, 17)
PROPOSED = OPENING + tuple(range(18, 51))

def positions(order):
    if any(type(row) is not int for row in order) or sorted(order) != list(range(1, 51)):
        raise ValueError("expected each original row 01–50 exactly once")
    return {row: index for index, row in enumerate(order)}

def inversions(order):
    at = positions(order)
    return [(required, outcome) for required, outcome in EDGES if at[required] >= at[outcome]]

def main():
    draft = Path(__file__).with_name("world1-outcomes.psv")
    with draft.open(newline="", encoding="utf-8") as handle:
        rows = list(csv.reader(handle, delimiter="|"))
    if any(len(row) != 5 for row in rows):
        raise ValueError("expected five fields for every draft row")
    ids = [int(row[0]) for row in rows]
    positions(ids)
    records = {row_id: row[1:] for row_id, row in zip(ids, rows)}
    if inversions(PROPOSED):
        raise ValueError("proposed order has inverted prerequisite edges")
    print("proposed_slot|draft_row|player_outcome|utility|witness|evidence_status")
    for slot, row in enumerate(PROPOSED, 1):
        print("|".join([f"{slot:02}", f"{row:02}", *records[row]]))

if __name__ == "__main__":
    main()

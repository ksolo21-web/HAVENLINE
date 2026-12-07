"""Overlay approved completion-card copy without changing frozen economy inputs."""
import json
from pathlib import Path

CARDS = Path(__file__).resolve().parents[2] / "HavenlineLevel1/levels/data/world1_level_cards.json"


def cards():
    return json.loads(CARDS.read_text(encoding="utf-8"))


def apply_card(row, card):
    if "goal" in card:
        row["goal"] = card["goal"]
    if "teaser" in card:
        row["teaser"] = card["teaser"]


def early_source_bytes(path):
    """Recover the hashed PR119 bytes after checking every presentation edit."""
    published = path.read_bytes()
    document = json.loads(published)
    approved = cards()

    def encoded():
        return (json.dumps(document, ensure_ascii=False, indent=1) + "\n").encode()

    if encoded() != published:
        raise ValueError("PR119 serialization changed")
    for row in document["levels"]:
        card = approved.get(str(row["local_level"]), {})
        if row.pop("teaser", None) != card.get("teaser"):
            raise ValueError("PR119 teaser differs from approved copy")
        original_titles = {4: "Planks and blocks enter the bill; five axes",
                           10: "Fuel depot and cargo apron"}
        if row["local_level"] in original_titles:
            if row["goal"] != card["goal"]:
                raise ValueError("Pinned level card differs from approved title")
            row["goal"] = original_titles[row["local_level"]]
    return encoded()

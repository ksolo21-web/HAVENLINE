"""Exercise the published level cards and the pinned bill/pace guards in Level 1 CI."""
import hashlib
import json
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
DATA = ROOT / "Data/levels"
SHIPPED = ROOT / "HavenlineLevel1/levels/data"


class CompletionData(unittest.TestCase):
    def test_authored_economy(self):
        for name in ("l01_l10", "l11_l50"):
            with self.subTest(band=name):
                subprocess.run([sys.executable, str(DATA / f"verify_world1_{name}.py")],
                               cwd=ROOT, check=True, stdout=subprocess.PIPE)

    def test_published_cards_match_the_game(self):
        cards = json.loads((SHIPPED / "world1_level_cards.json").read_text())
        self.assertEqual((DATA / "world1_l01_l10.json").read_bytes(),
                         (SHIPPED / "world1_l01_l10.json").read_bytes())
        headlines = [cards[str(i)]["teaser"]["headline"] for i in range(1, 50)]
        # Exact ordered copy approved in missions §2.1 on December 7.
        self.assertEqual(hashlib.sha256("\n".join(headlines).encode()).hexdigest(),
                         "a53c752f2d4cccaf04d09cb17a6e483a964476b9c5f7483a7db10192e5102de1")
        self.assertNotIn("teaser", cards.get("50", {}))
        for name in ("l01_l10", "l11_l50"):
            for row in json.loads((DATA / f"world1_{name}.json").read_text())["levels"]:
                ordinal = row["local_level"]
                card = cards.get(str(ordinal), {})
                with self.subTest(level=ordinal):
                    if "goal" in card:
                        self.assertEqual(row["goal"], card["goal"])
                    self.assertEqual(row.get("teaser"), card.get("teaser"))
                    if "teaser" in row:
                        self.assertLess(ordinal, 50)
                        self.assertTrue(row["teaser"]["headline"].startswith("Next: "))
                        self.assertTrue(row["teaser"]["kit"])
                    paid_ids = {item["id"] for item in row["items"]}
                    for old_id in card.get("receipt_aliases", {}):
                        self.assertIn(old_id, paid_ids)

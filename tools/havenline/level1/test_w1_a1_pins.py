"""Hosted no-secret guard for the published inert projection, not the source ZIP."""
import hashlib
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[3]
AUTHOR = ROOT / "Data/levels"
INDEX = ROOT / "Data/world1/a1_receipt_index.json"
AUTHOR_PINS = {
    "world1_l01_l10.json": "3c86092d671c5c9789e283ef2af6c0f49f89a8f222e7d1bbd4391651b24a16e1",
    "world1_l11_l50.json": "d43ecc957e9010e8087f47a40f541b19ecb5474de0a45303a91f54f0c78c65a4",
    "t85_rev7_source_contract.json": "700288e02ff315eed817f89a7e10931a110dcb08885e8cfce7fb776f2f055d1b",
    "t85_rev7_w1_l01_l50.csv": "2e15ce2f1e33451e338bfae70003da464af9fdd4f5502a2bc0dcd5105b996e96",
}
INDEX_SHA = "574c260f80515527d0f9d210cd7240a30e6a58d2eae0b22f58d2d38e1b086302"


class WorldOneA1Pins(unittest.TestCase):
    def test_frozen_authoring_inputs(self):
        for name, expected in AUTHOR_PINS.items():
            with self.subTest(name=name):
                self.assertEqual(hashlib.sha256((AUTHOR / name).read_bytes()).hexdigest(), expected)

    def test_exact_index(self):
        self.assertEqual(hashlib.sha256(INDEX.read_bytes()).hexdigest(), INDEX_SHA)

    def test_both_reviewed_native_a1_suites_exist(self):
        directory = ROOT / "HavenlineLevel1/tests/w1/a"
        for name in ("qa_a1_native_parity.gd", "qa_a1_registry.gd"):
            self.assertTrue((directory / name).is_file(), name)

    def test_inert_index_bounds(self):
        doc = json.loads(INDEX.read_bytes())
        self.assertEqual(doc["schema"], "havenline.world1.a1.receipt_index.v1")
        self.assertIs(doc["active"], False)
        self.assertEqual([l["campaign_ordinal"] for l in doc["levels"]], list(range(11, 51)))
        self.assertEqual(sum(len(l["items"]) for l in doc["levels"]), 979)
        self.assertEqual(sum(sum(i["bill"].values()) for l in doc["levels"] for i in l["items"]), 284596)


if __name__ == "__main__":
    unittest.main()

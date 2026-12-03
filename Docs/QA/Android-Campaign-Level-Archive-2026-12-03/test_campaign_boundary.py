import re
import unittest
from pathlib import Path
from test_verify_level1_apk import PackageTest
registry = Path("level_registry.gd").read_text()
names = sorted(set(re.findall(r'"(w1_l[0-9]{2}[.]json)"', registry)))
paths = ["assets/levels/data/" + n for n in names]
assert len(paths)==10
class CampaignArchiveBoundary(PackageTest):
    def test_missing_only_level_seven_not_detected_by_old_verifier(self):
        self.files["assets/data/levels/world1_l01_l10.json"] = b'{"levels":[1]}'
        self.files.update({p: b'{"fixture":true}' for p in paths if not p.endswith("w1_l07.json")})
        self.assertTrue(self.verify(True)["level_data_required"])
        self.assertEqual(set(paths) - self.files.keys(), {"assets/levels/data/w1_l07.json"})
    def test_new_files_do_not_satisfy_old_path_requirement(self):
        self.files.update({p: b'{"fixture":true}' for p in paths})
        with self.assertRaisesRegex(ValueError, "missing exported level data"):
            self.verify(True)
        self.assertFalse(self.verify(False)["level_data_required"])


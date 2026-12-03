import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import warnings
from zipfile import ZipFile

from check_level_assets import check

HERE = Path(__file__).resolve().parent
SOURCE = Path(os.environ.get("HAVENLINE_SOURCE", HERE)).resolve()
TARGET = "w1_l07.json"


class Cases(unittest.TestCase):
    def run_case(self, mode):
        with tempfile.TemporaryDirectory() as directory:
            archive = Path(directory) / "fixture.apk"
            with ZipFile(archive, "w") as z:
                for file in sorted((SOURCE / "levels/data").glob("w1_l*.json")):
                    name = f"assets/levels/data/{file.name}"
                    payload = file.read_bytes()
                    if file.name == TARGET and mode == "missing":
                        z.writestr("assets/data/levels/" + file.name, payload)
                        continue
                    if file.name == TARGET and mode == "stale":
                        payload = bytes([payload[0] ^ 1]) + payload[1:]
                    z.writestr(name, payload)
                    if file.name == TARGET and mode == "duplicate":
                        with warnings.catch_warnings():
                            warnings.simplefilter("ignore", UserWarning)
                            z.writestr(name, payload)
                z.writestr("assets/data/levels/world1_l01_l10.json", "{}")
            report = check(archive, SOURCE)
            self.assertEqual(len(report), 10)
            self.assertEqual([r["result"] for r in report if r["result"] != "ok"],
                             [] if mode == "ok" else
                             ["hash mismatch" if mode == "stale" else mode])
            result = subprocess.run([sys.executable, str(HERE / "check_level_assets.py"),
                                     str(archive), str(SOURCE)], capture_output=True)
            self.assertEqual(result.returncode, int(mode != "ok"))

    def test_exact_archive(self):
        self.run_case("ok")

    def test_wrong_path_is_missing(self):
        self.run_case("missing")

    def test_same_length_stale_level(self):
        self.run_case("stale")

    def test_duplicate_level(self):
        self.run_case("duplicate")


if __name__ == "__main__":
    unittest.main()

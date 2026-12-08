import struct
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

from android.verify_level1_apk import BUDGET, LEVELS, LIVE_IMPORTS, PACKAGE, inspect


class PackageTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.apk = Path(temporary.name) / "fixture.zip"
        self.manifest = (f"package: name='{PACKAGE}' versionCode='8' versionName='v'\n"
                         "minSdkVersion:'24'\ntargetSdkVersion:'35'\n")
        self.sha = "c" * 64
        self.cert = "Signer #1 certificate SHA-256 digest: " + self.sha
        name, scene = b"application/run/main_scene", b"res://field_opening.tscn"
        def field(data):
            return struct.pack("<I", len(data)) + data
        settings = b"ECFG" + struct.pack("<I", 1) + field(name) + field(struct.pack("<I", 4) + field(scene))
        self.scenes = {"field_opening.tscn": b"[gd_scene format=3]"}
        self.files = {"assets/assets.sparsepck": b"GDPC", "assets/project.binary": settings,
                      "assets/field_opening.tscn": self.scenes["field_opening.tscn"], "lib/arm64-v8a/libgodot_android.so": b"lib"}

        self.files.update({path: b'{"ordinal":1}' for path in LEVELS})
        self.files.update({f"assets/.godot/imported/{name}-0123456789{suffix}": b"resource"
                           for name, suffix in LIVE_IMPORTS.items()})

    def verify(self):
        with ZipFile(self.apk, "w") as archive:
            for path, data in self.files.items():
                archive.writestr(path, data)
        return inspect(self.apk, self.manifest, self.cert, self.sha, "v", 8, self.scenes)

    def test_valid(self):
        self.assertLess(self.verify()["bytes"], BUDGET)

    def test_exclusions(self):
        for path in ("assets/docs/note.txt", "assets/tests/test.gdc", "assets/qa_bad.gd.remap",
                     "lib/x86_64/extra.so"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                self.files[path] = b"file"
                self.verify()
            del self.files[path]

    def test_identity(self):
        original = self.manifest
        for manifest in (original.replace(PACKAGE, "other"), original.replace("'8'", "'9'"),
                         original.replace("'v'", "'v2'"), original + "uses-permission: name='android.permission.INTERNET'"):
            with self.subTest(manifest=manifest), self.assertRaises(ValueError):
                self.manifest = manifest
                self.verify()

    def test_cert(self):
        self.cert = self.cert.replace("c" * 64, "d" * 64)
        with self.assertRaises(ValueError):
            self.verify()

    def test_required_level_data(self):
        self.assertEqual(self.verify()["level_data_files"], 10)
        del self.files[LEVELS[-1]]
        with self.assertRaisesRegex(ValueError, "missing live level data"):
            self.verify()

    def test_old_scenes_art_and_import_outputs_are_denied(self):
        for path in ("assets/previews/manual_cast_input_preview.tscn", "assets/orbit_opening.gdc",
                     "assets/river_geometry.gd", "assets/levels/data/world1_l01_l10.json",
                     "assets/.godot/imported/Character1.glb-0123456789.scn",
                     "assets/.godot/imported/opening_gate_leaf.obj-0123456789.mesh",
                     "assets/.godot/imported/hearth_trial_02.glb-0123456789.scn",
                     "assets/.godot/imported/character1_portrait.png-0123456789.ctex"):
            with self.subTest(path=path):
                self.files[path] = b"old resource"
                with self.assertRaisesRegex(ValueError, "old playground content"):
                    self.verify()
                del self.files[path]
        self.files["assets/assets/lakeshore/river_geometry.gd"] = b"live resource"
        self.assertEqual(self.verify()["legacy_paths_found"], 0)

    def test_requires_each_live_imported_model_and_portrait(self):
        for name, suffix in LIVE_IMPORTS.items():
            with self.subTest(name=name):
                path = f"assets/.godot/imported/{name}-0123456789{suffix}"
                del self.files[path]
                with self.assertRaisesRegex(ValueError, "missing live imported asset"):
                    self.verify()
                self.files[path] = b"resource"

    def test_missing_scene(self):
        del self.files["assets/field_opening.tscn"]
        with self.assertRaises(KeyError):
            self.verify()

    def test_scene_must_match_source(self):
        self.files["assets/field_opening.tscn"] = b"a substitute scene"
        with self.assertRaisesRegex(ValueError, "differs from its source"):
            self.verify()

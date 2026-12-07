from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from zipfile import ZipFile

from android.grant_export import (
    STAND_IN, TABLE, TAG, check_presets, check_release_artifact, release_preset,
)


class TestGrantExport(unittest.TestCase):
    def test_shipping_and_debug_presets(self):
        debug = Path(__file__).with_name("export_presets.cfg")
        check_presets([debug], allow_ci_debug=True)
        with TemporaryDirectory() as directory:
            path = Path(directory) / "export_presets.cfg"
            clean = release_preset(debug.read_text()).replace("Android CI Debug", "World 1 PAD Release")
            path.write_text(clean)
            check_presets([path])
            path.write_text(clean.replace("havenline_window_metrics", TAG))
            with self.assertRaisesRegex(ValueError, "feature"):
                check_presets([path])
            path.write_text(clean.replace('exclude_filter="tests/*,', 'exclude_filter="'))
            with self.assertRaisesRegex(ValueError, "could export"):
                check_presets([path])

    def test_release_archive(self):
        with TemporaryDirectory() as directory:
            path = Path(directory) / "world_one.aab"
            for name, payload in (
                ("base/assets/" + STAND_IN + ".remap", b"fixture"),
                ("expanded/assets/" + TABLE, b"fixture"),
                ("base/assets/project.binary", TAG.encode()),
                ("base/assets/.godot/global_script_class_cache.cfg", b"field_test_grant_adapter"),
            ):
                with ZipFile(path, "w") as pack:
                    pack.writestr(name, payload)
                with self.assertRaises(ValueError):
                    check_release_artifact(path)
            with ZipFile(path, "w") as pack:
                pack.writestr("base/assets/project.binary", b"normal features")
            check_release_artifact(path)

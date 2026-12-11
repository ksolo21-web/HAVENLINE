import hashlib
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch

from android import asset_delivery as pad
from android.measure_asset_delivery import release_permissions


class AssetDeliveryTests(unittest.TestCase):
    def test_release_manifest_rejects_internet_permission(self):
        manifest = '<manifest xmlns:android="http://schemas.android.com/apk/res/android">{}</manifest>'
        vibration = '<uses-permission android:name="android.permission.VIBRATE"/>'
        self.assertEqual(release_permissions(manifest.format(vibration)), ["android.permission.VIBRATE"])
        internet = '<uses-permission-sdk-23 android:name="android.permission.INTERNET"/>'
        with self.assertRaisesRegex(ValueError, "requests INTERNET"):
            release_permissions(manifest.format(vibration + internet))

    def test_production_aliases_match_the_audited_imports(self):
        expected = {
            "straight_Meshy_straight.jpg": (("corner_Meshy_straight.jpg",),
                "5f2e6494f4296250e2117d196130d2916f64a06fd0ceeff086a3f8a62129f758"),
            "canonical_counter_CanonicalCounterPaint.jpg": (("self_service_counter_CanonicalCounterPaint.jpg",),
                "55e3a2ba9fc8b9f8191226006f5d2b993ff42e94c608aa863f25e850d688444b"),
            "dressed_block_0.jpg": (("finished_planks_0.jpg", "quarry_spindle_0.jpg", "shore_quarry_drill_0.jpg", "shore_saw_bench_0.jpg"),
                "8fcc714ef75065a230aa3b434ec9833acc952f15781c7bd30a5249ce002ade4c"),
            "eastern_watchtower_0.jpg": (("tower_bolt_0.jpg", "tower_launcher_0.jpg"),
                "ceea34cadf38e6038c0fc5d07850d8c24466de4cc56171771df671575717ca5d"),
        }
        self.assertEqual({canonical: (duplicates, digest) for canonical, duplicates, digest in pad.ALIASES}, expected)

    def alias_fixture(self, alt=b"same bytes"):
        return {
            "assets/right.jpg.import": pad.Resource(b'[remap]\npath="res://.godot/imported/right.ctex"\nuid="uid://right"\n'),
            "assets/left.jpg.import": pad.Resource(b'[remap]\npath="res://.godot/imported/left.ctex"\nuid="uid://left"\n'),
            ".godot/imported/right.ctex": pad.Resource(b"same bytes"),
            ".godot/imported/left.ctex": pad.Resource(alt),
        }

    def test_alias_reuses_only_identical_bytes_and_keeps_logical_identity(self):
        resources = self.alias_fixture()
        digest = hashlib.sha256(b"same bytes").hexdigest()
        with patch.object(pad, "ALIASES", (("right.jpg", ("left.jpg",), digest),)):
            receipts = pad.alias_textures(resources)
        self.assertNotIn(".godot/imported/left.ctex", resources)
        self.assertIn(b'uid="uid://left"', resources["assets/left.jpg.import"].data)
        self.assertEqual(pad.targets(resources["assets/left.jpg.import"]), [".godot/imported/right.ctex"])
        self.assertEqual(receipts[0]["sha256"], digest)
        self.assertEqual(receipts[0]["deduplicated_resource_bytes"], 10)
        self.assertEqual(resources[".godot/imported/right.ctex"].data, b"same bytes")

    def test_reintroduced_duplicate_or_direct_blob_dependency_cannot_bypass_guard(self):
        digest = hashlib.sha256(b"same bytes").hexdigest()
        with patch.object(pad, "ALIASES", (("right.jpg", ("left.jpg",), digest),)):
            with self.assertRaisesRegex(ValueError, "Texture bytes differ"):
                pad.alias_textures(self.alias_fixture(b"unrelated bytes"))
            resources = self.alias_fixture()
            resources["assets/legacy.tscn"] = pad.Resource(b'res://.godot/imported/left.ctex')
            with self.assertRaisesRegex(ValueError, "direct resource reference"):
                pad.alias_textures(resources)

    def test_unencrypted_sparse_payload_and_optional_pack_offsets(self):
        raw = b"GDPC" + struct.pack("<5IQQ", 4, 4, 7, 2, 6, 0, pad.HEADER_SIZE)
        header = raw + bytes(pad.HEADER_SIZE - len(raw))
        data = {"one.bin": pad.Resource(b"abc"), "two.bin": pad.Resource(b"efgh")}
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp)
            for name, payload in data.items():
                (directory / name).write_bytes(payload.data)
            (directory / "assets.sparsepck").write_bytes(header + pad.directory_bytes(data))
            self.assertEqual(pad.read_sparse(lambda name: (directory / name).read_bytes()), (header, data))
            dest = directory / "optional.pck"
            pad.write_pack(dest, header, data)
            output = dest.read_bytes()
            self.assertEqual(struct.unpack_from("<I", output, 20)[0], 2)
            self.assertEqual(output[112:115], b"abc")
            self.assertEqual(output[128:132], b"efgh")
            (directory / "one.bin").write_bytes(b"bad")
            with self.assertRaisesRegex(ValueError, "did not match its payload"):
                pad.read_sparse(lambda name: (directory / name).read_bytes())

    def test_install_time_bytes_move_into_the_named_gradle_module(self):
        core_name = "assets/tools/gathering.glb"
        base_name = "project.binary"
        resources = {core_name: pad.Resource(b"authored gathering model"),
                     base_name: pad.Resource(b"the Godot project")}
        for source, target in ((pad.EXPANDED_SCENE, ".godot/imported/canister.scn"),
                               (pad.SNOW_PREFIX + "snow_truck.glb.import", ".godot/imported/truck.scn"),
                               (pad.SNOW_PREFIX + "snow_garage.glb.import", ".godot/imported/garage.scn")):
            resources[source] = pad.Resource(f'[remap]\npath="res://{target}"\n'.encode())
            resources[target] = pad.Resource(f"scene for {source}".encode())
        header = b"GDPC" + struct.pack("<5IQQ", 4, 4, 7, 2, 6, 0, pad.HEADER_SIZE)
        header += bytes(pad.HEADER_SIZE - len(header))
        with tempfile.TemporaryDirectory() as temp, patch.object(pad, "ALIASES", ()):
            root = Path(temp)
            assets = root / "assetPackInstallTime/src/main/assets"
            for name, resource in resources.items():
                output = assets / name
                output.parent.mkdir(parents=True, exist_ok=True)
                output.write_bytes(resource.data)
            (assets / "assets.sparsepck").write_bytes(header + pad.directory_bytes(resources))
            (assets / "_cl_").write_bytes(b"command-line options")
            pad.partition(root, root)
            self.assertEqual((root / "field_core/src/main/assets" / core_name).read_bytes(), resources[core_name].data)
            self.assertEqual((root / "src/main/assets" / base_name).read_bytes(), resources[base_name].data)
            self.assertEqual(list(assets.rglob("*.glb")), [])
            self.assertTrue((root / "expanded_camp/src/main/assets/expanded_camp.pck").is_file())
            self.assertTrue((root / "snow_vehicles/src/main/assets/snow_vehicles.pck").is_file())


if __name__ == "__main__":
    unittest.main()

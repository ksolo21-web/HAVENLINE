import base64
import configparser
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
import xml.etree.ElementTree as ET

from android import oauth_android as oauth
from android.grant_export import check_presets, release_preset
from android.measure_asset_delivery import release_permissions

ANDROID = "{http://schemas.android.com/apk/res/android}"
# Same structure and markers as the pinned Godot 4.7.2 android_source.zip manifest.
MANIFEST = '''<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools">
    <application android:label="@string/godot_project_name_string" android:allowBackup="false">
        <activity
            android:name=".GodotApp"
            android:launchMode="singleInstancePerTask"
            android:exported="false" />
        <activity-alias
            android:name=".GodotAppLauncher"
            android:targetActivity=".GodotApp"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity-alias>

    </application>

</manifest>
'''
SCHEME_URI = "com.havenline.levelone.review://auth/callback"


def jwt(role):
    body = base64.urlsafe_b64encode(json.dumps({"role": role}).encode()).decode().rstrip("=")
    return "e30." + body + ".sig"


def env(**extra):
    values = {"HAVENLINE_SUPABASE_URL": "https://project-ref.supabase.test", "HAVENLINE_ANON_KEY": "sb_publishable_TEST_ONLY",
              "HAVENLINE_REDIRECT_URI": SCHEME_URI, "HAVENLINE_GOOGLE_LINK_ENABLED": "true"}
    values.update(extra)
    return values


class OAuthAndroidTests(unittest.TestCase):
    def stage(self, directory):
        root = Path(directory)
        project, build = root / "project", root / "build"
        (build / "src/main").mkdir(parents=True)
        project.mkdir()
        (build / "src/main/AndroidManifest.xml").write_text(MANIFEST)
        preset = release_preset(Path(__file__).with_name("export_presets.cfg").read_text()).replace(
            "Android CI Debug", "World 1 PAD Release")
        (project / "export_presets.cfg").write_text(preset)
        return project, build

    def test_redirect_validation(self):
        self.assertEqual(oauth.split_redirect(SCHEME_URI), ("com.havenline.levelone.review", "auth", "/callback"))
        self.assertEqual(oauth.split_redirect("https://play.example.test/auth/callback"), ("https", "play.example.test", "/auth/callback"))
        for bad in ("", "havenline://*", "havenline://auth", "http://x.test/cb", "havenline://auth/cb?x=1",
                    "REPLACE_ME://auth/callback", "com.your-app://auth/callback", "Havenline://auth/callback"):
            with self.assertRaises(ValueError, msg=bad):
                oauth.split_redirect(bad)

    def test_secret_keys_refused(self):
        for key in ("sb_secret_TEST_ONLY", jwt("service_role")):
            with self.assertRaisesRegex(ValueError, "server credential"):
                oauth.public_config(env(HAVENLINE_ANON_KEY=key))
        self.assertEqual(oauth.public_config(env(HAVENLINE_ANON_KEY=jwt("anon")))["anon_key"], jwt("anon"))
        with self.assertRaisesRegex(ValueError, "https"):
            oauth.public_config(env(HAVENLINE_SUPABASE_URL="http://project-ref.supabase.test"))

    def test_unset_redirect_changes_nothing(self):
        with TemporaryDirectory() as directory:
            project, build = self.stage(directory)
            before = (project / "export_presets.cfg").read_text(), (build / "src/main/AndroidManifest.xml").read_text()
            self.assertEqual(oauth.configure(project, build, project / "export_presets.cfg", env={}), {"oauth": False})
            after = (project / "export_presets.cfg").read_text(), (build / "src/main/AndroidManifest.xml").read_text()
            self.assertEqual(before, after)
            self.assertFalse((project / oauth.PUBLIC_CONFIG).exists())
            self.assertIn("permissions/internet=false", after[0])

    def test_configure_custom_scheme(self):
        with TemporaryDirectory() as directory:
            project, build = self.stage(directory)
            summary = oauth.configure(project, build, project / "export_presets.cfg", env=env())
            self.assertEqual(summary, {"oauth": True, "configured": True, "link_enabled": True, "app_link": False})
            self.assertNotIn("sb_publishable", json.dumps(summary))
            manifest = ET.fromstring((build / "src/main/AndroidManifest.xml").read_text())
            aliases = [a for a in manifest.iter("activity-alias") if a.get(ANDROID + "name") == oauth.ALIAS]
            self.assertEqual(len(aliases), 1)
            alias = aliases[0]
            self.assertEqual((alias.get(ANDROID + "targetActivity"), alias.get(ANDROID + "exported")), (".GodotApp", "true"))
            intent = alias.find("intent-filter")
            self.assertIsNone(intent.get(ANDROID + "autoVerify"))
            self.assertEqual({c.get(ANDROID + "name") for c in intent.iter("category")},
                             {"android.intent.category.DEFAULT", "android.intent.category.BROWSABLE"})
            self.assertEqual(intent.find("action").get(ANDROID + "name"), "android.intent.action.VIEW")
            data = intent.find("data")
            self.assertEqual((data.get(ANDROID + "scheme"), data.get(ANDROID + "host"), data.get(ANDROID + "path")),
                             ("com.havenline.levelone.review", "auth", "/callback"))
            self.assertIsNone(data.get(ANDROID + "pathPattern"))
            # The launcher alias is untouched.
            self.assertEqual(len(list(manifest.iter("activity-alias"))), 2)
            for name in oauth.BRIDGES:
                self.assertTrue((build / "src/main/java/com/godot/game" / name).is_file())
            preset = configparser.ConfigParser(interpolation=None)
            preset.read(project / "export_presets.cfg")
            options, section = preset["preset.0.options"], preset["preset.0"]
            self.assertEqual(options["permissions/internet"], "true")
            self.assertEqual(options["permissions/vibrate"], "true")
            self.assertIn(oauth.FEATURE, section["custom_features"])
            self.assertIn("havenline_window_metrics", section["custom_features"])
            self.assertIn(oauth.PUBLIC_CONFIG, section["include_filter"])
            check_presets([project / "export_presets.cfg"])
            config = configparser.ConfigParser(interpolation=None)
            config.read(project / oauth.PUBLIC_CONFIG)
            self.assertEqual(json.loads(config["account"]["redirect_uri"]), SCHEME_URI)
            self.assertEqual(json.loads(config["account"]["google_link_enabled"]), True)
            self.assertEqual(sorted(config["account"]), sorted(oauth.PUBLIC_KEYS))
            with self.assertRaisesRegex(ValueError, "already present"):
                oauth.patch_manifest(build / "src/main/AndroidManifest.xml", SCHEME_URI)

    def test_app_link_gets_auto_verify(self):
        with TemporaryDirectory() as directory:
            project, build = self.stage(directory)
            oauth.configure(project, build, project / "export_presets.cfg",
                            env=env(HAVENLINE_REDIRECT_URI="https://play.example.test/auth/callback"))
            manifest = ET.fromstring((build / "src/main/AndroidManifest.xml").read_text())
            intent = next(a for a in manifest.iter("activity-alias") if a.get(ANDROID + "name") == oauth.ALIAS).find("intent-filter")
            self.assertEqual(intent.get(ANDROID + "autoVerify"), "true")

    def test_internet_guard_is_opt_in(self):
        manifest = ('<manifest xmlns:android="http://schemas.android.com/apk/res/android">'
                    '<uses-permission android:name="android.permission.INTERNET"/></manifest>')
        with self.assertRaisesRegex(ValueError, "requests INTERNET"):
            release_permissions(manifest)
        self.assertEqual(release_permissions(manifest, allow_internet=True), ["android.permission.INTERNET"])

    def test_bridges_have_no_logging_or_secrets(self):
        for name in oauth.BRIDGES:
            source = Path(oauth.__file__).with_name(name).read_text()
            self.assertNotIn("Log.", source)
            self.assertNotIn("printStackTrace", source)
            self.assertIn("@Keep", source)


if __name__ == "__main__":
    unittest.main()

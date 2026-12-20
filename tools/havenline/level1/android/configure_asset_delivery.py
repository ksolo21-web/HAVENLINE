#!/usr/bin/env python3
"""Set up the verified Godot Gradle template for the full-quality World 1 AAB."""
import argparse
import json
import os
from pathlib import Path
from grant_export import check_presets, release_preset
import oauth_android

import shlex
import zipfile

DELIVERY = {"field_core": "install-time", "expanded_camp": "fast-follow", "snow_vehicles": "on-demand"}
BRIDGE = '''package com.godot.game;

import android.content.Context;
import com.google.android.play.core.assetpacks.AssetPackLocation;
import com.google.android.play.core.assetpacks.AssetPackManager;
import com.google.android.play.core.assetpacks.AssetPackManagerFactory;
import java.util.Collections;

public final class HavenlinePacks {
    private HavenlinePacks() {}

    public static String locate(Context context, String pack, boolean fetch) {
        if (!"expanded_camp".equals(pack) && !"snow_vehicles".equals(pack)) return "";
        AssetPackManager manager = AssetPackManagerFactory.getInstance(context);
        AssetPackLocation location = manager.getPackLocation(pack);
        if (location != null && location.assetsPath() != null) return location.assetsPath();
        if (fetch) manager.fetch(Collections.singletonList(pack));
        return "";
    }
}
'''


def replace_once(path, old, new):
    text = path.read_text()
    if text.count(old) != 1:
        raise ValueError(f"Unexpected pinned Gradle template text in {path.name}")
    path.write_text(text.replace(old, new))


def configure(project, template, receipts):
    android = project / "android"
    build = android / "build"
    build.mkdir(parents=True)
    (android / ".build_version").write_text("4.7.2.stable\n")
    with zipfile.ZipFile(template) as archive:
        archive.extractall(build)
    (build / ".gdignore").touch()
    gradle = build / "build.gradle"
    replace_once(gradle, 'assetPacks = [":assetPackInstallTime"]',
                 'assetPacks = [":field_core", ":expanded_camp", ":snow_vehicles"]')
    replace_once(gradle, "\ndependencies {\n",
                 '\ndependencies {\n    implementation "com.google.android.play:asset-delivery:2.3.0"\n    implementation "androidx.window:window-java:1.5.1"\n')
    replace_once(build / "settings.gradle", "include ':assetPackInstallTime'",
                 "include ':field_core', ':expanded_camp', ':snow_vehicles'")
    for pack, mode in DELIVERY.items():
        folder = build / pack
        folder.mkdir(exist_ok=True)
        (folder / "build.gradle").write_text(f'''plugins {{
    id 'com.android.asset-pack'
}}

assetPack {{
    packName = "{pack}"
    dynamicDelivery {{
        deliveryType = "{mode}"
    }}
}}
''')
    java = build / "src/main/java/com/godot/game/HavenlinePacks.java"
    java.write_text(BRIDGE)
    window = Path(__file__).with_name("HavenlineWindow.java")
    java.with_name(window.name).write_text(window.read_text())
    wrapper = build / "gradlew"
    wrapper.rename(build / "gradlew.original")
    (build / "gradlew.original").chmod(0o755)
    partitioner = Path(__file__).with_name("asset_delivery.py").resolve()
    wrapper.write_text(f'''#!/usr/bin/env bash
set -euo pipefail
build=$(cd "$(dirname "$0")" && pwd)
if [[ "$1" != copyAndRenameBinary ]]; then
    python3 {shlex.quote(str(partitioner))} "$build" {shlex.quote(str(receipts))}
fi
exec "$build/gradlew.original" "$@"
''')
    wrapper.chmod(0o755)

    preset = Path(__file__).with_name("export_presets.cfg").read_text()
    preset = preset.replace('name="Android CI Debug"', 'name="World 1 PAD Release"', 1)
    preset = preset.replace("gradle_build/use_gradle_build=false", "gradle_build/use_gradle_build=true\ngradle_build/export_format=1", 1)
    preset = preset.replace('package/unique_name="com.havenline.levelone.ci"', 'package/unique_name="com.havenline.levelone.pad"', 1)
    preset = preset.replace('package/name="Havenline CI Debug"', 'package/name="Havenline World 1 Review"', 1)
    # Sign the completed AAB outside Godot, so credentials never cross its
    # Gradle subprocess arguments or appear in exporter diagnostics.
    preset = release_preset(preset)
    preset = preset.replace("package/signed=true", "package/signed=false", 1)
    (project / "export_presets.cfg").write_text(preset)
    # Opt-in: only a supplied HAVENLINE_REDIRECT_URI adds internet, the
    # callback alias and the auth bridges. Otherwise the export is unchanged.
    oauth_android.configure(project, build, project / "export_presets.cfg")
    check_presets([project / "export_presets.cfg"])
    setting = Path(os.environ["XDG_CONFIG_HOME"]) / "godot/editor_settings-4.7.tres"
    setting.parent.mkdir(parents=True, exist_ok=True)
    sdk = json.dumps(os.environ["ANDROID_HOME"])
    jdk = json.dumps(os.environ["JAVA_HOME"])
    setting.write_text(f'''[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = {sdk}
export/android/java_sdk_path = {jdk}
''')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    parser.add_argument("template", type=Path)
    parser.add_argument("receipts", type=Path)
    args = parser.parse_args()
    configure(args.project.resolve(), args.template.resolve(), args.receipts.resolve())
    print("Configured verified Android template and three Play delivery modules.")


if __name__ == "__main__":
    main()

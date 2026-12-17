"""Inspect the installed-package manifest, Android signature and exported game."""
import argparse
import hashlib
import json
import re
import struct
import subprocess
from pathlib import Path, PurePosixPath
from zipfile import ZipFile
if __package__:
    from .grant_export import STAND_IN, TABLE
else:
    from grant_export import STAND_IN, TABLE


PACKAGE = "com.havenline.levelone.ci"
BUDGET = 352 * 1024**2
LEVELS = tuple(f"assets/levels/data/w1_l{level:02d}.json" for level in range(1, 11))
LEGACY_PATHS = (
    "opening.tscn",
    "orbit_opening.tscn",
    "opening.gd",
    "orbit_opening.gd",
    "opening_hud.gd",
    "orbit_hud.gd",
    "levels/data/world1_l01_l10.json",
    "levels/data/layout_pending.json",
    "accepted_t02_surface.gd",
    "customer/first_arrival_reconciliation.gd",
    "customer/first_counter_admission.gd",
    "customer/first_service_guard.gd",
    "customer/spatial_queue.gd",
    "field_conveyor_route.gd",
    "field_counter_attendant.gd",
    "field_roster_rider.gd",
    "field_stock_layout.gd",
    "resources/cooker_station_interface.gd",
    "resources/resource_precommit.gd",
    "resources/typed_receiver.gd",
    "river_geometry.gd",
    "terrain_source.gd",
    "assets/field_camp/opening_fence_panel.obj",
    "assets/field_camp/opening_gate_leaf.obj",
    "assets/field_camp/gate_post.obj",
    "assets/field_camp/opening_wood_grain.png",
    "assets/studio/hearth_trial_02.glb",
    "assets/studio/hearth_trial_02_0.jpg",
    "assets/studio/hearth_trial_02_1.jpg",
    "assets/studio/hearth_trial_02_2.jpg",
    "assets/characters/Character1.glb",
    "assets/characters/Character1Fresh.glb",
    "assets/characters/Character1Fresh_Image_0.png",
    "assets/characters/Character1Fresh_Image_1.png",
    "assets/characters/Character1Fresh_Image_2.png",
    "assets/characters/Character1_cartoon_character_3d_model_basecolor.jpg",
    "assets/characters/Character1_cartoon_character_3d_model_normal.jpg",
    "assets/characters/Character1_cartoon_character_3d_model_rm.jpg",
    "assets/settlement_people/expedition_owl.glb",
    "assets/settlement_people/expedition_owl_strike.glb",
    "assets/settlement_people/expedition_owl_OwlEightViewPlumage.jpg",
    "assets/field_ui/character1_portrait.png",
    # Old art kept in git but excluded by export_presets.cfg (no game code loads it):
    # the generic camp portrait (field_hud uses c1_coatA190 plus camp_portrait_c2..c4),
    # the field icon, the customer turnarounds, the survivor forester sheets, and the
    # pre-Loom settlement bodies replaced by assets/settlement_people/crew_*/cust_*.
    "assets/field_ui/camp_portrait.png",
    "assets/field/field_icon.png",
    "assets/settlement_people/customer_female_01_customer_female_01_turnaround.jpg",
    "assets/settlement_people/customer_male_01_customer_male_01_turnaround.jpg",
    "assets/settlement_people/survivor_male_01_forester_leather.png",
    "assets/settlement_people/survivor_male_01_forester_paint.png",
    "assets/settlement_people/survivor_male_01_forester_surface.png",
    "assets/settlement_people/survivor_male_01.glb",
    "assets/settlement_people/survivor_male_01.provenance.json",
    "assets/settlement_people/customer_female_01.glb",
    "assets/settlement_people/customer_male_01.glb",
)
LIVE_IMPORTS = {
    "Character1CoatA190.glb": ".scn",
    "expedition_owl_authored.glb": ".scn",
    "c1_coatA190_portrait.png": ".ctex",
    "camp_portrait_c2.png": ".ctex",
    "camp_portrait_c3.png": ".ctex",
    "camp_portrait_c4.png": ".ctex",
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def project_setting(settings, key):
    require(settings[:4] == b"ECFG", "invalid exported project settings")
    count, = struct.unpack_from("<I", settings, 4)
    cursor = 8

    def field():
        nonlocal cursor
        length, = struct.unpack_from("<I", settings, cursor)
        cursor += 4
        require(cursor + length <= len(settings), "truncated project setting")
        value = settings[cursor:cursor + length]
        cursor += length
        return value

    for _ in range(count):
        name, value = field(), field()
        if name == key.encode():
            kind, length = struct.unpack_from("<II", value)
            require(kind == 4 and length <= len(value) - 8, "invalid project setting: " + key)
            return value[8:8 + length].decode()
    raise ValueError("missing project setting: " + key)


def check_store_renders(archive, project):
    """Verify the actual Android package, not just the staged source folder."""
    slots = json.loads((project / "store/renders/manifest.json").read_text())["slots"]
    paths = [s["path"] for s in slots.values() if s["file"]]
    require(len(set(paths)) == 51, "incomplete store render manifest")
    packaged = {}
    for path in paths:
        source = project / path.removeprefix("res://")
        remap = Path(str(source) + ".import").read_text()
        match = re.search(r'^path="res://(\.godot/imported/[^"]+\.ctex)"', remap, re.M)
        require(match, "missing imported texture for " + path)
        texture = "assets/" + match.group(1)
        require(texture in archive.NameToInfo and archive.getinfo(texture).file_size > 0,
                "missing packaged store texture for " + path)
        with archive.open(texture) as stream:
            require(stream.read(4) == b"GST2", "invalid CTEX or LFS pointer for " + path)
        packaged[path] = texture
        print(f"APK store render: {path} -> {texture}")
    require(len(set(packaged.values())) == 51, "duplicate packaged store texture")
    return packaged


def check_world1_contents(names):
    root_paths = {name.lower() for name in names}
    imported = {PurePosixPath(name).name: name for name in root_paths
                if name.startswith("assets/.godot/imported/")}
    legacy = {name for name in root_paths if name.startswith(("assets/previews/", "assets/assets/studio/parts/"))}
    for source in LEGACY_PATHS:
        path = "assets/" + source.lower()
        variants = {path, *(path + suffix for suffix in (".uid", ".import", ".remap"))}
        if path.endswith(".gd"):
            variants.add(path + "c")
            variants.add(path + "e")
        legacy.update(variants & root_paths)
        stem = PurePosixPath(path).name + "-"
        legacy.update(full for name, full in imported.items() if name.startswith(stem))
    require(not legacy, "old playground content is packaged: " + ", ".join(sorted(legacy)))
    instances = {}
    for file, suffix in LIVE_IMPORTS.items():
        matches = sorted(full for name, full in imported.items()
                         if name.startswith(file.lower() + "-") and name.endswith(suffix))
        require(matches, "missing live imported asset: " + file)
        instances[file] = matches
    return instances


def inspect(apk, manifest, certificate, expected_cert, version, code, scenes, build_date=""):
    size = apk.stat().st_size
    require(0 < size < BUDGET, "APK exceeds size budget or is empty")
    package = re.search(r"^package: (.+)$", manifest, re.M)
    attributes = dict(re.findall(r"(\w+)='([^']*)'", package[1])) if package else {}
    require(attributes.get("name") == PACKAGE, "incorrect package")
    require(attributes.get("versionName") == version and attributes.get("versionCode") == str(code),
            "incorrect packaged version")
    require("android.permission.INTERNET" not in manifest, "unexpected INTERNET permission")
    sdk = [re.search(rf"^{label}:'(\d+)'$", manifest, re.M) for label in ("(?:minSdkVersion|sdkVersion)", "targetSdkVersion")]
    require(all(sdk), "missing SDK levels")
    digests = re.findall(r"^Signer #\d+ certificate SHA-256 digest: ([0-9a-fA-F]+)$", certificate, re.M)
    require([item.lower() for item in digests] == [expected_cert], "unexpected signing certificate")
    with ZipFile(apk) as archive:
        names = archive.namelist()
        paths = [PurePosixPath(name.lower()) for name in names]
        abis = {p.parts[1] for p in paths if p.suffix == ".so" and len(p.parts) >= 3 and p.parts[0] == "lib"}
        require(abis == {"arm64-v8a"} and "lib/arm64-v8a/libgodot_android.so" in names, "incorrect native ABI")
        require(len(names) == len(set(names)), "duplicate archive entries")
        allowed = {"assets/" + name for name in (STAND_IN, STAND_IN + ".remap", STAND_IN + ".uid", TABLE)}
        require(not any(str(p) not in allowed and ("tests" in p.parts or "docs" in p.parts or re.match(r"qa_.*\.gd(?:$|[c.]|\.remap)", p.name))
                        for p in paths), "excluded test or documentation is packaged")
        require(archive.read("assets/assets.sparsepck")[:4] == b"GDPC", "invalid Godot pack")
        scene = "field_opening.tscn"
        settings = archive.read("assets/project.binary")
        require(project_setting(settings, "application/run/main_scene") == "res://" + scene,
                "incorrect main scene")
        if build_date:
            require(project_setting(settings, "havenline/build/commit") == version.removeprefix("0.0.0-ci+")
                    and project_setting(settings, "havenline/build/date") == build_date,
                    "in-game build stamp differs from APK version or build date")
        for resource, source in scenes.items():
            require(archive.read("assets/" + resource) == source, "exported scene differs from its source")
        live = check_world1_contents(names)
        for level in LEVELS:
            require(level in names and bool(json.loads(archive.read(level))), "missing live level data: " + level)

    with apk.open("rb") as contents:
        digest = hashlib.file_digest(contents, "sha256").hexdigest()
    return dict(package=PACKAGE, version_name=version, version_code=int(code), min_sdk=int(sdk[0][1]),
                target_sdk=int(sdk[1][1]), abi="arm64-v8a", internet=False, debug_signature=True,
                main_scene=scene, source_scenes_checked=len(scenes), level_data_files=len(LEVELS), legacy_paths_found=0,
                live_imported_assets=live, bytes=size, budget_bytes=BUDGET, sha256=digest)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("apk", type=Path)
    p.add_argument("--tools", type=Path, required=True)
    p.add_argument("--cert", type=Path, required=True, help="ephemeral public certificate (DER)")
    p.add_argument("--sha", required=True)
    p.add_argument("--build-date", required=True)
    p.add_argument("--code", type=int, required=True)
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--report", type=Path, required=True)
    args = p.parse_args()
    def output(binary, *flags):
        return subprocess.check_output([args.tools / binary, *flags, args.apk], text=True, stderr=subprocess.DEVNULL)
    manifest = output("aapt2", "dump", "badging")
    cert = output("apksigner", "verify", "--print-certs")
    scenes = {"field_opening.tscn": (args.project / "field_opening.tscn").read_bytes()}
    report = inspect(args.apk, manifest, cert, hashlib.sha256(args.cert.read_bytes()).hexdigest(),
                     "0.0.0-ci+" + args.sha[:7], args.code, scenes, args.build_date)
    report["commit"] = args.sha
    report["build_date"] = args.build_date
    # The inventory is text evidence from the finished APK. Include both byte
    # counts so delivery planning can distinguish archived size from disk use.
    with ZipFile(args.apk) as archive:
        report["store_renders"] = check_store_renders(archive, args.project)
        report["store_render_count"] = len(report["store_renders"])
        entries = [
            {"path": item.filename, "apk_bytes": item.compress_size, "file_bytes": item.file_size}
            for item in archive.infolist() if not item.is_dir()
        ]
    report["zip_entry_bytes"] = sorted(entries, key=lambda item: (-item["apk_bytes"], item["path"]))
    args.report.write_text(json.dumps(report, indent=2) + "\n")
    for key, value in report.items():
        if key != "zip_entry_bytes":
            print(f"{key:20} {value}")


if __name__ == "__main__":
    main()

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
LEVELS = "data/levels/world1_l01_l10.json"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def main_scene(settings):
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
        if name == b"application/run/main_scene":
            kind, length = struct.unpack_from("<II", value)
            require(kind == 4 and length <= len(value) - 8, "invalid main scene setting")
            return value[8:8 + length].decode()
    raise ValueError("missing main scene setting")


def inspect(apk, manifest, certificate, expected_cert, version, code, needs_levels, scenes):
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
        require(main_scene(archive.read("assets/project.binary")) == "res://" + scene, "incorrect main scene")
        for resource, source in scenes.items():
            require(archive.read("assets/" + resource) == source, "exported scene differs from its source")
        if needs_levels:
            found = [n for n in names if n.lower() == "assets/" + LEVELS]
            require(len(found) == 1 and bool(json.loads(archive.read(found[0]))), "missing exported level data")
    with apk.open("rb") as contents:
        digest = hashlib.file_digest(contents, "sha256").hexdigest()
    return dict(package=PACKAGE, version_name=version, version_code=int(code), min_sdk=int(sdk[0][1]),
                target_sdk=int(sdk[1][1]), abi="arm64-v8a", internet=False, debug_signature=True,
                main_scene=scene, source_scenes_checked=len(scenes), level_data_required=needs_levels, bytes=size, budget_bytes=BUDGET, sha256=digest)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("apk", type=Path)
    p.add_argument("--tools", type=Path, required=True)
    p.add_argument("--cert", type=Path, required=True, help="ephemeral public certificate (DER)")
    p.add_argument("--sha", required=True)
    p.add_argument("--code", type=int, required=True)
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--report", type=Path, required=True)
    args = p.parse_args()
    def output(binary, *flags):
        return subprocess.check_output([args.tools / binary, *flags, args.apk], text=True, stderr=subprocess.DEVNULL)
    manifest = output("aapt2", "dump", "badging")
    cert = output("apksigner", "verify", "--print-certs")
    levels = any("world1_l01_l10.json" in f.read_text() for f in args.project.rglob("*.gd")
                 if "tests" not in f.parts and not f.name.startswith("qa_"))
    scenes = {"field_opening.tscn": (args.project / "field_opening.tscn").read_bytes()}
    for preview in ("previews/integrated_opening.tscn", "previews/manual_cast_input_preview.tscn"):
        if (args.project / preview).is_file():
            scenes[preview] = (args.project / preview).read_bytes()
    report = inspect(args.apk, manifest, cert, hashlib.sha256(args.cert.read_bytes()).hexdigest(),
                     "0.0.0-ci+" + args.sha[:7], args.code, levels, scenes)
    report["commit"] = args.sha
    # The inventory is text evidence from the finished APK. Include both byte
    # counts so delivery planning can distinguish archived size from disk use.
    with ZipFile(args.apk) as archive:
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

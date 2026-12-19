#!/usr/bin/env python3
"""Check a private signed bundle and publish only its measured size receipts."""
import csv
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
import zipfile

if __package__:
    from .asset_delivery import read_sparse
else:
    from asset_delivery import read_sparse

MODULES = ("base", "field_core", "expanded_camp", "snow_vehicles")
AUDIT = dict(zip(MODULES, (111_656_935, 133_849_583, 28_175_167, 22_598_198)))
ABI_SPEC = {"supportedAbis": ["arm64-v8a"], "supportedLocales": ["en"], "screenDensity": 420, "sdkVersion": 36}
CAP = 200_000_000
REPEAT_TOLERANCE_BYTES = 1_024


def capture(stage, arguments, strict_engine=False, cwd=None, env=None):
    try:
        run = subprocess.run(arguments, capture_output=True, text=True, timeout=300, cwd=cwd, env=env)
    except subprocess.TimeoutExpired:
        raise ValueError(f"{stage} exceeded its deadline") from None
    if strict_engine:
        output = run.stdout + "\n" + run.stderr
        checks = re.findall(r"^FAILED TRUCK: ([A-Za-z0-9 ,.()'_-]+)$", output, re.M)
        diagnostics = re.findall(r"^(?:ERROR:|SCRIPT ERROR|Parse Error)[^\n]*", output, re.M)
        if checks:
            print(f"{stage} failed checks: {', '.join(dict.fromkeys(checks))}")
        if diagnostics:
            references = sorted(set(re.findall(r"res://[A-Za-z0-9_./-]+", "\n".join(diagnostics))))
            print(f"{stage} reported {len(diagnostics)} engine diagnostics", *references[:8])
    if run.returncode:
        # Never reproduce subprocess arguments or signing diagnostics.
        raise ValueError(f"{stage} failed with exit {run.returncode}")
    if strict_engine and diagnostics:
        raise ValueError(f"{stage} reported an engine diagnostic")
    return run.stdout


def bounds(table):
    rows = list(csv.DictReader(line for line in table.splitlines() if line.strip()))
    if len(rows) != 1:
        raise ValueError("Expected one ARM64 device result from bundletool")
    return {key.lower(): int(rows[0][key]) for key in ("MIN", "MAX")}


def guarded_env(profile):
    (profile / "L1-DISPOSABLE").write_text("HAVENLINE-ALFRED-V3-DISPOSABLE\n")
    return {"PATH": os.environ["PATH"], "HOME": str(profile), "XDG_CONFIG_HOME": str(profile / "config"),
            "XDG_DATA_HOME": str(profile / "data"), "XDG_CACHE_HOME": str(profile / "cache")}


def earned_owner_fixture(private):
    project = private / "source" / "HavenlineLevel1"
    with tempfile.TemporaryDirectory(prefix="havenline-l1-v3-pad-fixture-", dir="/tmp") as temporary:
        profile = Path(temporary)
        args = ["godot", "--headless", "--audio-driver", "Dummy", "--fixed-fps", "60",
                "--path", str(project), "--script", "res://tests/qa_snow_truck.gd", "--",
                f"--l1-disposable-profile={profile}", "--lifecycle-fixture", "--pack-owner-fixture"]
        capture("Earned Level 27 vehicle fixture", args, strict_engine=True, cwd=profile, env=guarded_env(profile))
        source = profile / "pack-owner.json"
        if not source.is_file():
            raise ValueError("Vehicle QA did not produce its earned owner fixture")
        owner = private / "pack-owner.json"
        owner.write_bytes(source.read_bytes())
        return owner


def verify_boots(private, reports):
    owner = earned_owner_fixture(private)
    level_one_exit = private / "source" / "HavenlineLevel1" / "tests" / "fixtures" / "w1_l02_start_v18.json"
    cases = (("offline", [f"--level-one-exit={level_one_exit}"]), ("retired-owner", ["--legacy-owner"]),
             ("saved-owner", [f"--owner-snapshot={owner}"]))
    for tag, options in cases:
        with tempfile.TemporaryDirectory(prefix="havenline-l1-v3-pad-", dir="/tmp") as profile:
            profile = Path(profile)
            probe = Path(__file__).with_name("qa_asset_packs.gd").resolve()
            args = ["godot", "--headless", "--audio-driver", "Dummy", "--fixed-fps", "60", "--main-pack",
                    str(private / "offline.pck"), "--script", str(probe), "--",
                    f"--l1-disposable-profile={profile}", *options]
            logs = capture(f"Headless pack boot {tag}", args, strict_engine=True, cwd=profile, env=guarded_env(profile))
            receipt = next((line.split(" ", 1)[1] for line in logs.splitlines() if line.startswith("PAD_OFFLINE ")), "")
            if not receipt:
                raise ValueError(f"Pack boot lacked its {tag} receipt")
            (reports / f"pack-boot-{tag}.json").write_text(receipt + "\n")
    print("Verified fresh, retired-owner and earned-owner offline pack boots.")


def verify_install_time(archive):
    paths = set(archive.namelist())

    def read_file(name):
        entries = [f"{module}/assets/{name}" for module in ("base", "field_core")]
        found = [entry for entry in entries if entry in paths]
        if len(found) != 1:
            raise ValueError(f"Install-time resource must exist exactly once: {name}")
        return archive.read(found[0])

    _, resources = read_sparse(read_file)
    return {"resource_count": len(resources), "resource_bytes": sum(len(unit.data) for unit in resources.values())}


def release_permissions(manifest_xml, allow_internet=False):
    """INTERNET is refused unless the build opted into the OAuth scaffolding."""
    manifest = ET.fromstring(manifest_xml)
    name = "{http://schemas.android.com/apk/res/android}name"
    permissions = sorted({elem.attrib[name] for elem in manifest if elem.tag.startswith("uses-permission")})
    if "android.permission.INTERNET" in permissions and not allow_internet:
        raise ValueError("The World 1 release manifest requests INTERNET")
    return permissions


def generate_key(java, key, password):
    capture("Disposable signing key", [str(java / "keytool"), "-genkeypair", "-storetype", "PKCS12",
            "-keystore", str(key), "-storepass:file", str(password), "-alias", "review", "-keyalg", "RSA",
            "-keysize", "2048", "-validity", "1", "-dname", "CN=Disposable Havenline review"])


def build_apks(bundletool, bundle, output, spec, key, password):
    capture("ARM64 APKS generation", [*bundletool, "build-apks", f"--bundle={bundle}", f"--output={output}",
            f"--device-spec={spec}", f"--ks={key}", "--ks-key-alias=review", f"--ks-pass=file:{password}",
            f"--key-pass=file:{password}"])
    return [*bundletool, "get-size", "total", f"--apks={output}", f"--device-spec={spec}"]


def base_repeatability(base, repeated):
    delta = max(abs(base[bound] - repeated[bound]) for bound in base)
    return {"initial": base, "independently_signed": repeated, "max_absolute_delta_bytes": delta,
            "tolerance_bytes": REPEAT_TOLERANCE_BYTES, "within_tolerance": delta <= REPEAT_TOLERANCE_BYTES}


def main():
    private, reports, sha = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
    if sys.argv[4:] == ["--boot-only"]:
        verify_boots(private, reports)
        return
    java = Path(os.environ["JAVA_HOME"]) / "bin"
    bundletool = [str(java / "java"), "-jar", os.environ["BUNDLETOOL_JAR"]]
    unsigned = private / "world-one.aab"
    bundle = private / "review.aab"
    apks = private / "review.apks"
    spec = private / "arm64-device.json"
    spec.write_text(json.dumps(ABI_SPEC))
    key = private / "disposable.p12"
    password = private / "signing-pass"
    password.write_text(secrets.token_hex(24) + "\n")
    generate_key(java, key, password)
    capture("Private AAB signing", [str(java / "jarsigner"), "-keystore", str(key), "-storepass:file", str(password),
            "-signedjar", str(bundle), str(unsigned), "review"])
    capture("AAB validation", [*bundletool, "validate", f"--bundle={bundle}"])
    permissions = release_permissions(capture("Release base manifest", [*bundletool, "dump", "manifest", f"--bundle={bundle}", "--module=base"]),
                                      allow_internet=bool(os.environ.get("HAVENLINE_REDIRECT_URI", "").strip()))
    query = build_apks(bundletool, bundle, apks, spec, key, password)

    sizes = {name: {"aab_payload_bytes": 0, "aab_compressed_bytes": 0, "audit_proxy_bytes": AUDIT[name]} for name in MODULES}
    with zipfile.ZipFile(bundle) as archive:
        for member in archive.infolist():
            module = member.filename.split("/", 1)[0]
            if member.is_dir() or module not in sizes:
                continue
            sizes[module]["aab_payload_bytes"] += member.file_size
            sizes[module]["aab_compressed_bytes"] += member.compress_size
        for name in MODULES[2:]:
            if f"{name}/assets/{name}.pck" not in archive.namelist():
                raise ValueError(f"Missing packaged {name} payload")
        core_art = any(member.filename.startswith("field_core/assets/") and not member.is_dir() for member in archive.infolist())
        if "base/assets/assets.sparsepck" not in archive.namelist() or not core_art:
            raise ValueError("Missing install-time payload or Godot boot index")
        install_time_resources = verify_install_time(archive)

    base = bounds(capture("Bundletool base download size", [*query, "--modules=base"]))
    # Rebuild APKs from the same validated AAB so the second key isolates APK signing.
    repeat_key = private / "repeat.p12"
    generate_key(java, repeat_key, password)
    repeat_query = build_apks(bundletool, bundle, private / "repeat.apks", spec, repeat_key, password)
    repeat_base = bounds(capture("Bundletool independently signed base size", [*repeat_query, "--modules=base"]))
    repeatability = base_repeatability(base, repeat_base)
    with bundle.open("rb") as source:
        repeatability["input_aab_sha256"] = hashlib.file_digest(source, "sha256").hexdigest()
    base_plus_pack = {name: bounds(capture(f"Bundletool base and {name} download size", [*query, f"--modules=base,{name}"]))
                      for name in MODULES[1:]}
    # Bundletool includes the base APKs when an asset module is selected.
    estimates = {"base": base}
    for name, bounds_with_pack in base_plus_pack.items():
        estimates[name] = {key: bounds_with_pack[key] - base[key] for key in base}
        if min(estimates[name].values()) <= 0:
            raise ValueError(f"Bundletool could not isolate a positive download for {name}")
    install = base_plus_pack["field_core"]

    for name in MODULES:
        sizes[name]["bundletool_download_bytes"] = estimates[name]
    signed_bytes = bundle.stat().st_size
    payload = {"commit": sha, "device": ABI_SPEC, "base_download_cap_bytes": CAP, "modules": sizes,
               "release_permissions": permissions,
               "signed_aab_file_bytes": signed_bytes,
               "bundletool_install_time_download_bytes": install,
               "base_below_download_cap": max(base["max"], repeat_base["max"]) < CAP,
               "base_repeatability": repeatability, "install_time_sparse_manifest_verified": install_time_resources,
               "aliases": json.loads((private / "asset-aliases.json").read_text())}
    (reports / "aab-size.json").write_text(json.dumps(payload, indent=2) + "\n")
    lines = ["# World 1 Play Asset Delivery size", "", f"Commit `{sha}`. Device profile ARM64, API 36, 420 dpi.", "",
             "| Module | AAB payload bytes | AAB compressed bytes | Bundletool max download bytes | Prior APK proxy bytes |",
             "| --- | ---: | ---: | ---: | ---: |"]
    for name, entry in sizes.items():
        lines.append(f"| `{name}` | {entry['aab_payload_bytes']:,} | {entry['aab_compressed_bytes']:,} | {estimates[name]['max']:,} | {AUDIT[name]:,} |")
    lines.extend(["", f"The signed AAB file is {signed_bytes:,} bytes.", "Each pack download is the change in the bundletool result after adding that pack to `base`.",
                  f"Bundletool install-time estimate is {install['max']:,} bytes at the high bound.",
                  f"The base estimate is {base['max']:,} bytes against the 200,000,000-byte cap.",
                  f"Independent APK signing on the same AAB measured {repeat_base['max']:,} bytes.",
                  f"The maximum difference was {repeatability['max_absolute_delta_bytes']:,} bytes "
                  f"against the {REPEAT_TOLERANCE_BYTES:,}-byte repeatability tolerance."])
    (reports / "aab-size.md").write_text("\n".join(lines) + "\n")
    if not payload["base_below_download_cap"]:
        raise ValueError("The measured base APK download exceeds 200 MB")
    if not repeatability["within_tolerance"]:
        raise ValueError("Independent APK signing exceeded the same-bundle measurement tolerance")
    print("Validated the private AAB, confirmed base size repeatability, and measured four modules.")


if __name__ == "__main__":
    try:
        main()
    except ValueError as error:
        raise SystemExit(str(error)) from None

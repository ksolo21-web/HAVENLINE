#!/usr/bin/env python3
"""Extract the verified Android game for Linux Godot tests, optionally recompiling scripts."""
import argparse
import hashlib
import json
import shutil
import subprocess
import tempfile
from pathlib import Path, PurePosixPath
from zipfile import ZipFile

from sparse_index import apply_overrides, entry, read_index

APK_SHA256 = "d4fe0f63e3c0e31d1198887dee2c2cd74ad4cdde799bd30ff6feee1cf359af83"
INDEX = "assets/assets.sparsepck"
HERE = Path(__file__).resolve().parent

def read_manifest():
    return json.loads((HERE / "script-manifest.json").read_text())

def verify_apk(apk_path, archive, manifest):
    with apk_path.open("rb") as stream:
        actual = hashlib.file_digest(stream, "sha256").hexdigest()
    if actual != APK_SHA256:
        raise ValueError(f"Expected the original signed 0.10.7 APK. Received SHA-256 {actual}.")
    index = archive.read(INDEX)
    _, rows = read_index(index)
    expected = {n[7:] for n in archive.namelist() if n.startswith("assets/") and not n.endswith("/")}
    if set(rows) != expected - {"_cl_", "assets.sparsepck"}:
        raise ValueError("APK sparse resource directory does not cover the expected members.")
    for n, expected_row in rows.items():
        if entry(archive, n) != expected_row:
            raise ValueError(f"Incorrect APK sparse entry for {n}")
    if {r["apk_member"] for r in manifest.values()} != {"assets/" + n for n in rows if n.endswith(".gdc")}:
        raise ValueError("Packaged script list differs from the source manifest.")
    return index, rows

def compile_source(source, manifest, godot):
    # The export tokenizer writes bytecode without loading gameplay scenes.
    # The runtime below still uses the APK’s exact assets and project settings.
    with tempfile.TemporaryDirectory(prefix="havenline-compiler-") as working:
        build = Path(working)
        for relative in manifest:
            target = build / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source / relative, target)
        (build / "project.godot").write_text('config_version=5\n[application]\nrun/main_scene="res://test.tscn"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        (build / "test.tscn").write_text('[gd_scene format=3]\n[node name="T" type="Node"]\n')
        (build / "export_presets.cfg").write_text(
            '[preset.0]\nname="Runtime"\nplatform="Linux"\nrunnable=true\nexport_filter="all_resources"\n'
            'include_filter=""\nexclude_filter=""\nscript_export_mode=2\n\n'
            '[preset.0.options]\nbinary_format/architecture="x86_64"\n'
        )
        packed = build / "runtime.zip"
        command = [godot, "--headless", "--path", str(build), "--export-pack", "Runtime", str(packed)]
        result = subprocess.run(command, capture_output=True, text=True, check=False)
        if result.returncode or not packed.is_file():
            raise RuntimeError(result.stdout + result.stderr)
        with ZipFile(packed) as payload:
            return {row["apk_member"]: payload.read(row["apk_member"][7:]) for row in manifest.values()}

def verify_unchanged_sources(source, manifest, patches):
    for path, row in manifest.items():
        original = hashlib.sha256((source / path).read_bytes()).hexdigest()
        if original != row["source_sha256"]:
            continue
        if hashlib.sha256(patches[row["apk_member"]]).hexdigest() != row["shipped_gdc_sha256"]:
            raise ValueError(f"Unedited {path} did not compile to shipped bytes. Use Godot 4.7.2.")

def prepare(apk_path, output, source, godot):
    if output.exists():
        raise FileExistsError(f"Use a new output directory: {output}")
    manifest = read_manifest()
    with ZipFile(apk_path) as apk:
        index, rows = verify_apk(apk_path, apk, manifest)
        patches = {}
        if source:
            payload = compile_source(source, manifest, godot)
            verify_unchanged_sources(source, manifest, payload)
            patches = {name: data for name, data in payload.items() if apk.read(name) != data}
        output.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix=".havenline-runtime-", dir=output.parent) as staging:
            stage = Path(staging) / "assets"
            stage.mkdir()
            for item in apk.infolist():
                if not item.filename.startswith("assets/") or item.is_dir():
                    continue
                name = item.filename[7:]
                if PurePosixPath(name).is_absolute() or ".." in PurePosixPath(name).parts or "\\" in name:
                    raise ValueError(f"Unexpected asset path: {name}")
                dest = stage / name
                dest.parent.mkdir(parents=True, exist_ok=True)
                if item.filename == INDEX:
                    dest.write_bytes(apply_overrides(apk, patches) if patches else index)
                elif item.filename in patches:
                    dest.write_bytes(patches[item.filename])
                else:
                    with apk.open(item) as origin, dest.open("wb") as target:
                        shutil.copyfileobj(origin, target, 1024 * 1024)
            stage.rename(output)
    return {"apk_sha256": APK_SHA256, "indexed_resources": len(rows), "scripts": len(manifest),
            "source_overrides": sorted(patches), "pack": str(output / "assets.sparsepck")}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--source", type=Path, help="Use the branch's HavenlineLevel1 directory to recompile edited GDScript.")
    parser.add_argument("--godot", default="godot")
    args = parser.parse_args()
    print(json.dumps(prepare(args.apk.resolve(), args.output.resolve(), args.source, args.godot), indent=2))

if __name__ == "__main__":
    main()

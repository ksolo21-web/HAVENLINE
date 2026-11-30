"""Apply the crude oil runtime delta to the signed 0.10.5 playground."""
import argparse
import hashlib
import shutil
import struct
from pathlib import Path
from zipfile import ZipFile
from sparse_index import apply_overrides, read_index

BASE_SHA256 = "c4b2d4b3bd54187b0a9face3c23bb821f8650b1ae96984caff6b42b3e608209c"
CHANGE_ROOT = Path(__file__).resolve().parent
INDEX = "assets/assets.sparsepck"

def bump_manifest(data):
    previous = "0.10.5-playground".encode("utf-16le")
    version = "0.10.6-playground".encode("utf-16le")
    if data.count(previous) != 1:
        raise ValueError("Unexpected Android version name")
    data = bytearray(data.replace(previous, version))
    cursor = 8
    ids = ()
    changes = 0
    while cursor < len(data):
        kind, header_size, size = struct.unpack_from("<HHI", data, cursor)
        if size < header_size or header_size < 8:
            raise ValueError("Malformed Android manifest")
        if kind == 0x180:
            ids = struct.unpack_from("<%dI" % ((size - header_size) // 4), data, cursor + header_size)
        if kind == 0x102:
            ext = cursor + header_size
            start, stride, count = struct.unpack_from("<HHH", data, ext + 8)
            for i in range(count):
                at = ext + start + i * stride
                key = struct.unpack_from("<I", data, at + 4)[0]
                if key < len(ids) and ids[key] == 0x0101021b:
                    if struct.unpack_from("<I", data, at + 16)[0] != 15:
                        raise ValueError("Unexpected Android version code")
                    struct.pack_into("<I", data, at + 16, 16)
                    changes += 1
        cursor += size
    if changes != 1:
        raise ValueError("Expected one Android version code")
    return data

def package(source, overrides, output):
    with source.open("rb") as signed:
        if hashlib.file_digest(signed, "sha256").hexdigest() != BASE_SHA256:
            raise ValueError("Wrong Android base APK")
    with ZipFile(overrides) as changes:
        delta = {"assets/" + name: changes.read(name) for name in changes.namelist()}
    with ZipFile(source) as src, ZipFile(output, "w") as dst:
        _, rows = read_index(src.read(INDEX))
        if not delta or not all(p.endswith(".gdc") and p[7:] in rows for p in delta):
            raise ValueError("Expected only existing Android script entries")
        replacements = {**delta, INDEX: apply_overrides(src, delta)}
        replacements["AndroidManifest.xml"] = bump_manifest(src.read("AndroidManifest.xml"))
        for item in src.infolist():
            name = item.filename
            if name.startswith("META-INF/") and (name.endswith((".RSA", ".SF", ".DSA", ".EC")) or name == "META-INF/MANIFEST.MF"):
                continue
            item.extra = b""
            if name in replacements:
                dst.writestr(item, replacements[name])
            else:
                with src.open(item) as reader, dst.open(item, "w") as writer:
                    shutil.copyfileobj(reader, writer, 1024 * 1024)

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ["source", "overrides", "output"]:
        parser.add_argument(key, type=Path)
    args = parser.parse_args()
    if args.output.resolve() in [args.source.resolve(), args.overrides.resolve()]:
        parser.error("Provide a separate output file")
    package(args.source, args.overrides, args.output)

"""Refresh build metadata and the launch-report display without changing gameplay."""
from pathlib import Path
from zipfile import ZipFile
import argparse
import hashlib
import struct
import shutil

BASE_SHA256 = "dd820c20da8842ff4084b5d35cf69c37587dc0cf4c438c7a39af67d9646b4a50"

def bump_manifest(data):
    previous = "0.10.6-playground".encode("utf-16le")
    version = "0.10.7-playground".encode("utf-16le")
    assert data.count(previous) == 1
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
                    assert struct.unpack_from("<I", data, at + 16)[0] == 16
                    struct.pack_into("<I", data, at + 16, 17)
                    changes += 1
        cursor += size
    assert changes == 1
    return data

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("source", "report_dex", "output"):
        parser.add_argument(key, type=Path)
    args = parser.parse_args()
    assert args.output.resolve() not in (args.source.resolve(), args.report_dex.resolve())
    with args.source.open("rb") as apk:
        assert hashlib.file_digest(apk, "sha256").hexdigest() == BASE_SHA256
    dex = args.report_dex.read_bytes()
    assert b"getLongVersionCode" in dex and b"getPackageInfo" in dex and b"Havenline 0.10." not in dex
    with ZipFile(args.source) as src, ZipFile(args.output, "w") as dst:
        assert "classes14.dex" in src.namelist()
        for item in src.infolist():
            item.extra = b""
            name = item.filename
            if name.startswith("META-INF/") and (name.endswith((".RSA", ".SF", ".DSA", ".EC")) or name == "META-INF/MANIFEST.MF"):
                continue
            if name == "classes14.dex":
                dst.writestr(item, dex)
            elif name == "AndroidManifest.xml":
                dst.writestr(item, bump_manifest(src.read(name)))
            else:
                with src.open(item) as reader, dst.open(item, "w") as writer:
                    shutil.copyfileobj(reader, writer, 1024 * 1024)

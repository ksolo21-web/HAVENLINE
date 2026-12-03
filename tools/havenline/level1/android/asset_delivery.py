#!/usr/bin/env python3
"""Partition the unsigned Godot 4.7.2 Android sparse export before Gradle packages it."""
import argparse
from dataclasses import dataclass
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import struct

CORE_PREFIXES = tuple(f"assets/{name}/" for name in (
    "characters", "studio", "t06", "tools", "field_camp", "reference_forest",
))
SNOW_PREFIX = "assets/snow_truck/"
EXPANDED_SCENE = "assets/station_kit/fuel_canister.glb.import"
# (canonical source filename, duplicate source filenames, SHA-256 of identical imported bytes)
ALIASES = (
    ("straight_Meshy_straight.jpg", ("corner_Meshy_straight.jpg",),
     "5f2e6494f4296250e2117d196130d2916f64a06fd0ceeff086a3f8a62129f758"),
    ("canonical_counter_CanonicalCounterPaint.jpg", ("self_service_counter_CanonicalCounterPaint.jpg",),
     "55e3a2ba9fc8b9f8191226006f5d2b993ff42e94c608aa863f25e850d688444b"),
    ("dressed_block_0.jpg", ("finished_planks_0.jpg", "quarry_spindle_0.jpg", "shore_quarry_drill_0.jpg", "shore_saw_bench_0.jpg"),
     "8fcc714ef75065a230aa3b434ec9833acc952f15781c7bd30a5249ce002ade4c"),
    ("eastern_watchtower_0.jpg", ("tower_bolt_0.jpg", "tower_launcher_0.jpg"),
     "ceea34cadf38e6038c0fc5d07850d8c24466de4cc56171771df671575717ca5d"),
)
REMAP = re.compile(rb'^path(?:\.\w+)?="res://([^"]+)"', re.M)
U32 = struct.Struct("<I")
U64 = struct.Struct("<Q")
ENTRY = struct.Struct("<QQ16sI")
HEADER_SIZE = 104


@dataclass(frozen=True)
class Resource:
    data: bytes

    def entry(self, name, offset=0):
        path = name.encode("utf-8")
        path += bytes(-len(path) % 4)
        return U32.pack(len(path)) + path + ENTRY.pack(offset, len(self.data), hashlib.md5(self.data).digest(), 0)


def read_sparse(read_file):
    data = read_file("assets.sparsepck")
    if len(data) < HEADER_SIZE + 4 or data[:4] != b"GDPC" or struct.unpack_from("<5I", data, 4) != (4, 4, 7, 2, 6):
        raise ValueError("Expected the unencrypted Godot 4.7.2 sparse manifest")
    file_base, directory = struct.unpack_from("<QQ", data, 24)
    if file_base != 0 or directory != HEADER_SIZE:
        raise ValueError("Unexpected sparse pack layout")
    count, = U32.unpack_from(data, directory)
    pos = directory + 4
    resources = {}
    for _ in range(count):
        length, = U32.unpack_from(data, pos)
        pos += 4
        name = data[pos:pos + length].rstrip(b"\0").decode("utf-8")
        pos += length
        path = PurePosixPath(name)
        if not name or path.is_absolute() or ".." in path.parts or str(path) != name or name in resources:
            raise ValueError("Invalid or repeated resource name in sparse manifest")
        offset, size, checksum, flags = ENTRY.unpack_from(data, pos)
        pos += ENTRY.size
        payload = read_file(name)
        if offset or flags or size != len(payload) or hashlib.md5(payload).digest() != checksum:
            raise ValueError(f"Sparse resource entry did not match its payload: {name}")
        resources[name] = Resource(payload)
    if pos != len(data):
        raise ValueError("Unexpected trailing bytes in sparse manifest")
    return data[:directory], resources


def directory_bytes(resources, offsets=None):
    return U32.pack(len(resources)) + b"".join(
        obj.entry(name, 0 if offsets is None else offsets[name]) for name, obj in sorted(resources.items())
    )


def write_pack(path, header, resources):
    header = bytearray(header)
    U32.pack_into(header, 20, 2)  # Normal unencrypted pack; offsets are relative to file_base.
    file_base = 112
    U64.pack_into(header, 24, file_base)
    offsets = {}
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("wb") as pack:
        pack.write(header)
        pack.write(bytes(file_base - len(header)))
        for name, obj in sorted(resources.items()):
            offsets[name] = pack.tell() - file_base
            pack.write(obj.data)
            pack.write(bytes(-pack.tell() % 16))
        directory = pack.tell()
        pack.write(directory_bytes(resources, offsets))
        pack.seek(32)
        pack.write(U64.pack(directory))


def targets(resource):
    return [match.decode("utf-8") for match in REMAP.findall(resource.data)]


def alias_textures(resources):
    def lookup(filename):
        matches = [key for key in resources if PurePosixPath(key).name == filename + ".import"]
        if len(matches) != 1:
            raise ValueError(f"Expected one exported import for {filename}")
        return matches[0]

    receipts = []
    delete = set()
    for canonical, duplicates, digest in ALIASES:
        original = lookup(canonical)
        sources = targets(resources[original])
        if len(sources) != 1 or hashlib.sha256(resources[sources[0]].data).hexdigest() != digest:
            raise ValueError(f"Canonical imported texture changed: {canonical}")
        canonical_blob = sources[0]
        for duplicate in duplicates:
            import_name = lookup(duplicate)
            alternatives = targets(resources[import_name])
            if len(alternatives) != 1 or alternatives[0] == canonical_blob:
                raise ValueError(f"Expected a separate exported texture for {duplicate}")
            old_blob = alternatives[0]
            data = resources[old_blob].data
            if hashlib.sha256(data).hexdigest() != digest or data != resources[canonical_blob].data:
                raise ValueError(f"Texture bytes differ: {duplicate}")
            # Keep the source path and UID in the import stub. Redirect only its
            # texture payload, after proving that no other resource names the old blob.
            needle = ("res://" + old_blob).encode()
            if any(needle in item.data for name, item in resources.items() if name != import_name):
                raise ValueError(f"A direct resource reference still needs {old_blob}")
            resources[import_name] = Resource(resources[import_name].data.replace(needle, ("res://" + canonical_blob).encode()))
            delete.add(old_blob)
            receipts.append({"canonical_import": original, "alias_import": import_name,
                             "sha256": digest, "deduplicated_resource_bytes": len(data)})
    for name in delete:
        resources.pop(name)
    return receipts


def partition(root, suite_export):
    assets = root / "assetPackInstallTime/src/main/assets"
    header, source = read_sparse(lambda name: (assets / name).read_bytes())
    resources = dict(source)
    receipts = alias_textures(resources)
    snow = {name for name in resources if name.startswith(SNOW_PREFIX)}
    for name in list(snow):
        if name.endswith(".import"):
            snow.update(targets(resources[name]))
    expanded = {EXPANDED_SCENE, *targets(resources[EXPANDED_SCENE])}
    if not {SNOW_PREFIX + "snow_truck.glb.import", SNOW_PREFIX + "snow_garage.glb.import"} <= snow or len(expanded) < 2 or snow & expanded:
        raise ValueError("Invalid optional asset pack partition")
    for pack, names in (("snow_vehicles", snow), ("expanded_camp", expanded)):
        write_pack(root / f"{pack}/src/main/assets/{pack}.pck", header, {name: resources.pop(name) for name in names})

    # Both install-time APKs are visible via Android AssetManager at startup.
    # Leave the mandatory art in field_core and use base for the boot index,
    # scripts, manifests and other shared assets without changing any res:// paths.
    core = {name for name in resources if name.startswith(CORE_PREFIXES)}
    for name in list(core):
        if name.endswith(".import"):
            core.update(targets(resources[name]))
    base = root / "src/main/assets"
    field_core = root / "field_core/src/main/assets"
    base.mkdir(parents=True, exist_ok=True)
    for name, unit in resources.items():
        old = assets / name
        dest = (field_core if name in core else base) / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        if unit == source[name]:
            old.replace(dest)
        else:
            dest.write_bytes(unit.data)
            old.unlink()
    for name in source.keys() - resources.keys():
        (assets / name).unlink()
    (assets / "assets.sparsepck").unlink()
    (base / "assets.sparsepck").write_bytes(header + directory_bytes(resources))
    (assets / "_cl_").replace(base / "_cl_")
    write_pack(suite_export / "offline.pck", header, resources)
    (suite_export / "asset-aliases.json").write_text(json.dumps(receipts, indent=2) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("template", type=Path)
    parser.add_argument("receipt_folder", type=Path)
    args = parser.parse_args()
    args.receipt_folder.mkdir(parents=True, exist_ok=True)
    partition(args.template, args.receipt_folder)
    print("Packed the install-time resources and both optional modules.")


if __name__ == "__main__":
    main()

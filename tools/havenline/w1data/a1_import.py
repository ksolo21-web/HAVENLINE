#!/usr/bin/env python3
"""Verify the approved design archive and build a non-runtime A1 index."""
import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import stat
import subprocess
import sys
import tempfile
import zipfile

ARCHIVE_SHA = "03d406c882b0b3e0f78bfcc4e72813b92a1d6bedf383d36bd9cae90fb98bc7ed"
MANIFEST_SHA = "4d01c8a7b7fdfb91803b7d3010ca46dd67e2e5502ded09d9e268d593abb2688f"
SOURCE_SHA = "0bda18b396ebb14fdbef72c3a59131f7ac4e81c1a3aa395575329d1fb998a544"
PIN = "c7749caf08782ef60b9bf2b00eb3a3816e540236"
BASELINE_SHA = "3c86092d671c5c9789e283ef2af6c0f49f89a8f222e7d1bbd4391651b24a16e1"
SCHEMA = "havenline.world1.a1.receipt_index.v1"
RESOURCES = frozenset("blocks coal frame fuel meat metal planks rubber slate steel stone wood".split())
KINDS = frozenset(("content_step", "named_unlock", "project"))


def expect(condition, label):
    if not condition:
        raise ValueError(label)


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def project(archive_root):
    data = archive_root / "data-pack"
    source = data / "world1_l11_l50.patched.json"
    expect(sha(source) == SOURCE_SHA, "source payload hash changed")
    doc = json.loads(source.read_bytes())
    expect(isinstance(doc["levels"], list) and len(doc["levels"]) == 40, "expected 40 levels")
    rows = []
    for level, n in zip(doc["levels"], range(11, 51), strict=True):
        key = f"W1-L{n:02d}"
        expect(level["world_id"] == "world_01" and level["level_key"] == key
               and type(level["local_level"]) is int and level["local_level"] == n
               and type(level["campaign_ordinal"]) is int and level["campaign_ordinal"] == n,
               f"{key}: wrong level identity")
        items, totals = {}, {}
        for item in level["items"]:
            name, kind, bill = item["id"], item["kind"], item["bill"]
            expect(isinstance(name, str) and name and name not in items, f"{key}: duplicate or invalid raw receipt ID")
            expect(kind in KINDS, f"{key}/{name}: invalid kind")
            expect(isinstance(bill, dict) and bool(bill) and set(bill) <= RESOURCES,
                   f"{key}/{name}: unsupported material")
            for material, count in bill.items():
                expect(type(count) is int and count > 0, f"{key}/{name}: invalid amount")
                totals[material] = totals.get(material, 0) + count
            items[name] = {"id": name, "kind": kind, "bill": bill}
        expect(totals == {k: v for k, v in level["bill_bundles"].items() if v}
               and sum(totals.values()) == level["bill_total_bundles"], f"{key}: bill conservation")
        rows.append({"level_key": key, "world_id": "world_01", "local_level": n, "campaign_ordinal": n,
                     "items": list(items.values())})
    return {"schema": SCHEMA, "active": False, "immutable_source_commit": PIN,
            "archive_sha256": ARCHIVE_SHA, "manifest_sha256": MANIFEST_SHA,
            "level_payload_sha256": SOURCE_SHA, "frozen_l01_l10_sha256": BASELINE_SHA,
            "levels": rows}


def encode(value):
    return (json.dumps(value, sort_keys=True, ensure_ascii=True, separators=(",", ":")) + "\n").encode()


def extract_verified(archive, root):
    with archive.open("rb") as handle:
        snapshot = handle.read(619072)
    expect(len(snapshot) == 619071 and hashlib.sha256(snapshot).hexdigest() == ARCHIVE_SHA,
           "unapproved archive hash or size")
    with zipfile.ZipFile(io.BytesIO(snapshot)) as z:
        files = z.infolist()
        names = [f.filename for f in files]
        expect(len(files) == len(set(names)) == 106, "incorrect member set")
        for f in files:
            p = PurePosixPath(f.filename)
            expect(len(p.parts) >= 2 and p.parts[0] in ("data-pack", "tools")
                   and not p.is_absolute() and ".." not in p.parts and p.as_posix() == f.filename
                   and not f.is_dir() and not stat.S_ISLNK(f.external_attr >> 16),
                   "unsafe archive member")
        z.extractall(root)
    expect(sha(root / "data-pack/manifest.json") == MANIFEST_SHA, "unapproved manifest identity")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("approved_zip", type=Path)
    mode = cli.add_mutually_exclusive_group(required=True)
    mode.add_argument("--check", type=Path, help="Compare projection with a tracked candidate")
    mode.add_argument("--out", type=Path, help="Create a new projection file, never overwrite")
    args = cli.parse_args()
    try:
        with tempfile.TemporaryDirectory(prefix="havenline-a1-") as temp:
            root = Path(temp)
            extract_verified(args.approved_zip, root)
            subprocess.run([sys.executable, "-B", "tools/validate_all.py"], cwd=root, check=True)
            encoded = encode(project(root))
        if args.check:
            expect(args.check.read_bytes() == encoded, "tracked projection differs from checked input")
        else:
            with args.out.open("xb") as f:
                f.write(encoded)
        print("A1 PASS: exact archive + full validators + deterministic inert receipt index")
        return 0
    except (OSError, KeyError, TypeError, ValueError, zipfile.BadZipFile, subprocess.CalledProcessError) as exc:
        print(f"A1 FAIL: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())

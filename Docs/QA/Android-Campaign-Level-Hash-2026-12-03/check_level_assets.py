"""Compare Android campaign assets with a checkout at the build's source SHA."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
from zipfile import BadZipFile, ZipFile


def check(archive, project):
    data = project / "levels" / "data"
    registry = (project / "levels" / "level_registry.gd").read_text()
    match = re.search(r'^const WORLD_01\s*:?=\s*(\[[^\]]+\])', registry, re.M)
    if not match:
        raise ValueError("Cannot locate WORLD_01 in the shipping registry")
    names = json.loads(match.group(1))
    expected = [f"w1_l{i:02}.json" for i in range(1, len(names)+1)]
    if not names or names != expected:
        raise ValueError("Unexpected World 1 registry entries")
    report = []
    with ZipFile(archive) as z:
        for name in names:
            member = f"assets/levels/data/{name}"
            source = (data / name).read_bytes()
            digest = sha256(source).hexdigest()
            entries = [item for item in z.infolist() if item.filename == member]
            row = {"path": member, "source_sha256": digest}
            if len(entries) != 1:
                row["result"] = "missing" if not entries else "duplicate"
            elif entries[0].file_size != len(source):
                row["result"] = "size mismatch"
            else:
                row["apk_sha256"] = sha256(z.read(entries[0])).hexdigest()
                row["result"] = "ok" if row["apk_sha256"] == digest else "hash mismatch"
            report.append(row)
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("source_project", type=Path)
    args = parser.parse_args()
    try:
        report = check(args.archive, args.source_project)
    except (ValueError, OSError, BadZipFile) as exc:
        parser.exit(1, f"Could not verify: {exc}\n")
    print(json.dumps(report, indent=2))
    raise SystemExit(any(row["result"] != "ok" for row in report))

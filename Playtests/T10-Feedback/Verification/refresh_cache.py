"""Refresh the three stock-layout caches from authoring-bake's native purchase log."""
import base64
import gzip
import json
import re
import sys
from pathlib import Path
import zstandard

log = Path(sys.argv[1]).read_text().splitlines()
for token, module, name in [
    ("CAPTURE_PLAN", "field_conveyor_network", "STANDARD_PLANS"),
    ("CAPTURE_AISLES", "field_conveyor_aisles", "STANDARD_AISLES"),
]:
    entries = {}
    for line in log:
        if line.startswith(token + " "):
            _, key, value = line.split()
            raw = zstandard.ZstdDecompressor().decompress(base64.b64decode(value))
            entries[key] = base64.b64encode(gzip.compress(raw, mtime=0)).decode()
    if not entries:
        raise SystemExit("No " + token + " records in native purchase log")
    path = Path(sys.argv[2]) / (module + ".gd")
    contents = path.read_text()
    expression = r"(?s)(const " + name + r": Dictionary = )\{.*?\n\}"
    contents, count = re.subn(expression, lambda m: m[1] + json.dumps(entries, indent=1), contents)
    if count != 1:
        raise SystemExit(f"Could not locate {name} in {path}")
    path.write_text(contents)

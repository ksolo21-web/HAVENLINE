#!/usr/bin/env python3
"""Adversarial preservation checks using temporary variants of the real source."""
import argparse
import contextlib
import copy
import io
import json
from pathlib import Path
import struct
import tempfile

import img2_adapter as adapter


def write_glb(path, doc, binary):
    jb = json.dumps(doc, separators=(",", ":")).encode()
    jb += b" " * (-len(jb) % 4)
    binary = bytes(binary) + b"\0" * (-len(binary) % 4)
    body = struct.pack("<II", len(jb), 0x4e4f534a) + jb
    body += struct.pack("<II", len(binary), 0x004e4942) + binary
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, len(body)+12) + body)


def replace_accessor(doc, binary, index, rows):
    accessor = doc["accessors"][index]
    view = doc["bufferViews"][accessor["bufferView"]]
    fmt, size = adapter.rigmod._COMPONENT_FORMATS[accessor["componentType"]]
    n = adapter.rigmod._TYPE_COMPONENTS[accessor["type"]]
    stride = view.get("byteStride", n*size)
    start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    for i, row in enumerate(rows):
        if accessor["componentType"] != 5126:
            row = [int(x) for x in row]
        data = struct.pack("<"+fmt*n, *row)
        binary[start+i*stride:start+i*stride+len(data)] = data


def run(source, baseline, destination):
    doc, original_bin, _ = adapter.rigmod.parse_glb(source)
    original_hash = adapter.digest(source.read_bytes())
    primitive = doc["meshes"][0]["primitives"][0]
    position = primitive["attributes"]["POSITION"]
    count = doc["accessors"][position]["count"]
    idx = primitive["indices"]
    indices = [int(x[0]) for x in adapter.rigmod.read_accessor(doc, original_bin, idx)]
    findings = []
    with tempfile.TemporaryDirectory(prefix="img2-preservation-check-") as temporary:
        tmp = Path(temporary)
        for case in ("identical", "vertex_reorder", "reversed_winding", "changed_uv", "changed_texture"):
            binary = bytearray(original_bin)
            if case == "vertex_reorder":
                for ai in primitive["attributes"].values():
                    rows = adapter.rigmod.read_accessor(doc, original_bin, ai)
                    replace_accessor(doc, binary, ai, list(reversed(rows)))
                replace_accessor(doc, binary, idx, [[count-1-i] for i in indices])
            elif case == "reversed_winding":
                values = list(indices)
                for i in range(0, len(values), 3):
                    values[i+1], values[i+2] = values[i+2], values[i+1]
                replace_accessor(doc, binary, idx, [[i] for i in values])
            elif case == "changed_uv":
                ai = primitive["attributes"]["TEXCOORD_0"]
                rows = [list(r) for r in adapter.rigmod.read_accessor(doc, original_bin, ai)]
                rows[indices[0]][0] += 0.001
                replace_accessor(doc, binary, ai, rows)
            elif case == "changed_texture":
                view = doc["bufferViews"][doc["images"][0]["bufferView"]]
                binary[view.get("byteOffset", 0)+64] ^= 1
            path = tmp / f"{case}.glb"
            write_glb(path, doc, binary)
            result_dir = tmp / case
            with contextlib.redirect_stdout(io.StringIO()):
                adapter.compare(argparse.Namespace(glb=str(path), source_evidence=str(baseline), out=str(result_dir)))
            result = json.loads((result_dir/"comparison.json").read_text())
            exact_expected = case == "identical"
            reorder_expected = case in ("identical", "vertex_reorder")
            passed = result["exactSourcePreservation"] == exact_expected and result["reorderOnlyEquivalent"] == reorder_expected
            findings.append({"case": case, "pass": passed,
                "exactPreservation": result["exactSourcePreservation"], "expectedExact": exact_expected,
                "reorderEquivalent": result["reorderOnlyEquivalent"], "expectedReorder": reorder_expected,
                "upstreamDecodedBufferParity": result["strictUpstreamBufferParity"]["ok"]})
    unchanged = adapter.digest(source.read_bytes()) == original_hash
    report = {"sourceSha256": original_hash, "sourceUnchanged": unchanged, "checks": findings,
        "passed": unchanged and all(f["pass"] for f in findings),
        "scope": "Verifier behavior under actual source vertex permutation, winding reversal, UV edit and texture byte edit; not character quality approval"}
    adapter.save(destination, report)
    print(json.dumps(report, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("source", type=Path)
    p.add_argument("baseline", type=Path)
    p.add_argument("--out", type=Path, required=True)
    a = p.parse_args()
    raise SystemExit(run(a.source, a.baseline, a.out))

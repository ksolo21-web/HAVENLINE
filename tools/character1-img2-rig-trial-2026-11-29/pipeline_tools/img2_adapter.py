#!/usr/bin/env python3
"""Run pinned img2threejs measurements on real GLBs without changing their bytes.

Strict buffer parity and reorder-only surface equivalence are reported separately.
No contact, visual-quality, or full-rig approval is inferred from landmark sampling.
"""
from __future__ import annotations

import argparse
import array
import base64
from collections import Counter
import hashlib
import importlib
import json
import math
import os
from pathlib import Path
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
PLUGIN = ROOT / "img2threejs-plugin-character"
os.environ.setdefault("IMG2_HOME", str(ROOT / "img2-runtime"))
sys.path.insert(0, str(PLUGIN / "tools"))
rigmod = importlib.import_module("rig_glb_reference")
parity = importlib.import_module("rig_mesh_parity")
features = importlib.import_module("anim_clip_features")


def digest(data):
    return hashlib.sha256(data).hexdigest()


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()


def save(path, data):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2, allow_nan=False) + "\n")


def packed_accessor(doc, binary, index):
    a = doc["accessors"][index]
    if "sparse" in a:
        raise ValueError(f"Sparse accessor {index} requires a supported decoder; no proof emitted")
    fmt, component_bytes = rigmod._COMPONENT_FORMATS[a["componentType"]]
    size = component_bytes * rigmod._TYPE_COMPONENTS[a["type"]]
    if "bufferView" not in a:
        return bytes(size * a["count"])
    v = doc["bufferViews"][a["bufferView"]]
    if v.get("buffer", 0) != 0:
        raise ValueError("External buffers are unsupported")
    start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = v.get("byteStride", size)
    return b"".join(binary[start+i*stride:start+i*stride+size] for i in range(a["count"]))


def image_fingerprints(doc, binary):
    result = []
    for i, image in enumerate(doc.get("images", [])):
        if "bufferView" in image:
            view = doc["bufferViews"][image["bufferView"]]
            if view.get("buffer", 0) != 0:
                raise ValueError("External image buffer is unsupported")
            start = view.get("byteOffset", 0)
            data = binary[start:start+view["byteLength"]]
        elif image.get("uri", "").startswith("data:") and ";base64," in image["uri"]:
            data = base64.b64decode(image["uri"].split(",", 1)[1], validate=True)
        else:
            raise ValueError(f"Image {i} is external/unresolved; texture preservation is untested")
        result.append({"imageIndex": i, "mimeType": image.get("mimeType"),
                       "byteLength": len(data), "sha256": digest(data)})
    return result


def material_signature(doc, image_hashes, index):
    if index is None:
        return {"material": "omitted-default"}

    def resolve(value, key=""):
        if isinstance(value, list):
            return [resolve(v) for v in value]
        if not isinstance(value, dict):
            return value
        out = {k: resolve(v, k) for k, v in value.items() if k not in ("name", "extras")}
        if key.endswith("Texture") and "index" in value:
            texture = doc["textures"][value["index"]]
            source = texture.get("source")
            if source is None:
                raise ValueError("Extension-only texture source needs explicit decoder")
            sampler = doc.get("samplers", [])[texture["sampler"]] if "sampler" in texture else {}
            out["index"] = {"imageSha256": image_hashes[source]["sha256"], "sampler": sampler,
                            "extensions": texture.get("extensions", {})}
        return out

    return resolve(doc["materials"][index])


def inventory(path):
    path = Path(path).resolve()
    before = digest(path.read_bytes())
    doc, binary, metadata = rigmod.parse_glb(path)
    image_hashes = image_fingerprints(doc, binary)
    rig = rigmod.read_rig(path)
    worlds = rigmod.rest_world_matrices(rig)
    meshes, primitives, tri_hashes, vertex_hashes, unsupported = [], [], [], [], []
    topology_triangles, topology_vertices, ambiguous_vertices = [], [], 0
    primitive_instances = []
    for mi, mesh in enumerate(doc.get("meshes", [])):
        instance_worlds = [list(worlds[ni]) for ni, n in enumerate(doc.get("nodes", [])) if n.get("mesh") == mi]
        for pi, primitive in enumerate(mesh.get("primitives", [])):
            key = f"mesh-{mi:04d}/primitive-{pi:04d}"
            attrs, fingerprints, decoded = {}, {}, {}
            for semantic, ai in sorted(primitive.get("attributes", {}).items()):
                a = doc["accessors"][ai]
                values = rigmod.read_accessor(doc, binary, ai)
                flat = [x for row in values for x in row]
                target = {"POSITION": "position", "NORMAL": "normal", "TEXCOORD_0": "uv",
                          "JOINTS_0": "skinIndex", "WEIGHTS_0": "skinWeight"}.get(semantic, semantic)
                attrs[target] = flat
                if semantic.startswith(("JOINTS_", "WEIGHTS_")):
                    continue
                decoded[semantic] = values
                raw = packed_accessor(doc, binary, ai)
                fingerprints[semantic] = {"accessor": ai, "componentType": a["componentType"],
                    "type": a["type"], "count": a["count"], "normalized": a.get("normalized", False),
                    "packedByteLength": len(raw), "packedSha256": digest(raw)}
            count = len(decoded["POSITION"])
            if "indices" in primitive:
                ii = primitive["indices"]
                indices = [int(row[0]) for row in rigmod.read_accessor(doc, binary, ii)]
                a = doc["accessors"][ii]
                fingerprints["INDICES"] = {"accessor": ii, "componentType": a["componentType"],
                    "type": a["type"], "count": a["count"],
                    "packedSha256": digest(packed_accessor(doc, binary, ii))}
            else:
                indices = list(range(count))
                fingerprints["INDICES"] = {"implicitSequential": True, "count": len(indices)}
            if any(i < 0 or i >= count for i in indices):
                raise ValueError(f"{key}: out-of-range index")
            mat = material_signature(doc, image_hashes, primitive.get("material"))
            mat_hash = digest(canonical(mat))
            row = {"name": key, "attributes": attrs, "index": indices}
            meshes.append(row)
            primitive_report = {"key": key, "vertexCount": count, "indexCount": len(indices),
                "mode": primitive.get("mode", 4), "attributes": fingerprints,
                "materialSignature": mat, "materialSignatureSha256": mat_hash,
                "meshNodeRestWorldMatrices": instance_worlds,
                "bounds": {"minimum": [min(v[a] for v in decoded["POSITION"]) for a in range(3)],
                           "maximum": [max(v[a] for v in decoded["POSITION"]) for a in range(3)]}}
            primitives.append(primitive_report)
            if primitive.get("mode", 4) != 4 or primitive.get("targets"):
                unsupported.append({"primitive": key, "reason": "Only triangle lists without morph targets have reorder proof"})
                continue
            if len(indices) % 3:
                raise ValueError(f"{key}: triangle list index count is not divisible by three")
            semantics = sorted(decoded)
            prefix = canonical(semantics) + b"|"
            corners = []
            for vi in range(count):
                raw = prefix + b"".join(struct.pack("<"+"d"*len(decoded[s][vi]), *decoded[s][vi]) for s in semantics)
                corners.append(hashlib.sha256(raw).digest())
            vertex_hashes.extend(corners)
            # Attribute-identical seam vertices cannot be identified by position/UV alone.
            # Refine vertex identities using oriented triangle incidence. If ambiguity
            # remains, do not claim that an attribute match proves a vertex bijection.
            colored = list(corners)
            for _ in range(3):
                incidence = [[] for _ in range(count)]
                for ti in range(0, len(indices), 3):
                    ia, ib, ic = indices[ti:ti+3]
                    incidence[ia].append(colored[ib]+colored[ic])
                    incidence[ib].append(colored[ic]+colored[ia])
                    incidence[ic].append(colored[ia]+colored[ib])
                colored = [hashlib.sha256(corners[i]+b"".join(sorted(incidence[i]))).digest() for i in range(count)]
            ambiguity = sum(n for n in Counter(colored).values() if n > 1)
            ambiguous_vertices += ambiguity
            topology_vertices.extend(colored)
            ph = []
            for ti in range(0, len(indices), 3):
                a, b, c = (corners[indices[ti+j]] for j in range(3))
                triangle = min(a+b+c, b+c+a, c+a+b)  # cyclic rotations only; winding is retained
                h = hashlib.sha256(bytes.fromhex(mat_hash)+triangle).digest()
                ph.append(h)
                tri_hashes.append(h)
                a, b, c = (colored[indices[ti+j]] for j in range(3))
                topology_triangles.append(hashlib.sha256(bytes.fromhex(mat_hash)+min(a+b+c,b+c+a,c+a+b)).digest())
            primitive_instances.append({"triangleDigest": digest(b"".join(sorted(ph))),
                "instanceMatrices": sorted(instance_worlds)})
    result = {"kind": "havenline.img2-source-fingerprints-v1", "path": str(path),
        "fileSha256": before, "fileBytes": path.stat().st_size,
        "meshCount": len(doc.get("meshes", [])), "primitiveCount": len(primitives),
        "vertexCount": sum(p["vertexCount"] for p in primitives),
        "triangleCount": sum(p["indexCount"]//3 for p in primitives if p["mode"] == 4),
        "nodeCount": len(doc.get("nodes", [])), "skinCount": len(doc.get("skins", [])),
        "jointCounts": [len(s.get("joints", [])) for s in doc.get("skins", [])],
        "clips": [{"name": c.name, "duration": c.duration, "channelCount": len(c.channels)} for c in rig.clips],
        "primitives": primitives, "images": image_hashes,
        "reorderSignature": {"coordinateFrame": "mesh-local bind geometry; no tolerance, alignment, or nearest-neighbor match",
            "orientedTriangleAttributeMaterialMultisetSha256": digest(b"".join(sorted(tri_hashes))),
            "vertexAttributeMultisetSha256": digest(b"".join(sorted(vertex_hashes))),
            "vertexTopologyColorMultisetSha256": digest(b"".join(sorted(topology_vertices))),
            "orientedTopologyTriangleMultisetSha256": digest(b"".join(sorted(topology_triangles))),
            "ambiguousVertexCountAfterTopologyRefinement": ambiguous_vertices,
            "primitiveInstances": sorted(primitive_instances, key=lambda p: canonical(p)),
            "unsupported": unsupported},
        "limitations": ["Geometry fingerprints do not validate skin weights or motion",
            "Canonical triangles preserve winding and per-corner attributes, but are distinct from buffer-byte parity",
            "Coordinate changes, rounding, changed materials, vertex splitting or welding require separate diagnosis; no approximate proof is used"]}
    if digest(path.read_bytes()) != before:
        raise RuntimeError("Source bytes changed while reading")
    return {"meshes": meshes}, result, rig


def freeze(args):
    out = Path(args.out)
    payload, report, rig = inventory(args.glb)
    save(out / "mesh-payload.json", payload)
    save(out / "fingerprints.json", report)
    manifest = parity.freeze(payload)
    save(out / "mesh-manifest.json", manifest.to_dict())
    save(out / "freeze-self-verification.json", parity.verify(manifest, payload).to_dict())
    save(out / "rig-inventory.json", rig.to_dict())
    print(json.dumps({k: report[k] for k in ["fileSha256", "meshCount", "vertexCount", "triangleCount", "jointCounts", "clips"]}))


def compare(args):
    source = Path(args.source_evidence)
    payload, report, _ = inventory(args.glb)
    baseline = json.loads((source / "fingerprints.json").read_text())
    manifest = parity.Manifest.from_dict(json.loads((source / "mesh-manifest.json").read_text()))
    strict = parity.verify(manifest, payload).to_dict()
    a, b = baseline["reorderSignature"], report["reorderSignature"]
    def accessor_evidence(fingerprint):
        return [{s: {k:v for k,v in a.items() if k != "accessor"}
                 for s,a in p["attributes"].items()} for p in fingerprint["primitives"]]
    raw_equal = accessor_evidence(baseline) == accessor_evidence(report)
    material_equal = [p["materialSignature"] for p in baseline["primitives"]] == [p["materialSignature"] for p in report["primitives"]]
    supported = not a["unsupported"] and not b["unsupported"] and not a["ambiguousVertexCountAfterTopologyRefinement"] and not b["ambiguousVertexCountAfterTopologyRefinement"]
    matches = {"orientedTrianglesAndAttributes": a["orientedTriangleAttributeMaterialMultisetSha256"] == b["orientedTriangleAttributeMaterialMultisetSha256"],
        "vertexAttributeMultiset": a["vertexAttributeMultisetSha256"] == b["vertexAttributeMultisetSha256"],
        "uniqueVertexTopologyColors": a["vertexTopologyColorMultisetSha256"] == b["vertexTopologyColorMultisetSha256"],
        "orientedTriangleTopology": a["orientedTopologyTriangleMultisetSha256"] == b["orientedTopologyTriangleMultisetSha256"],
        "meshInstancesAndRestTransforms": a["primitiveInstances"] == b["primitiveInstances"],
        "imageBytes": sorted(i["sha256"] for i in baseline["images"]) == sorted(i["sha256"] for i in report["images"])}
    answer = {"sourceSha256": baseline["fileSha256"], "candidateSha256": report["fileSha256"],
        "strictUpstreamBufferParity": strict, "exactReorderChecks": matches,
        "rawPackedAccessorBytesAndEncodingEqual": raw_equal,
        "materialSemanticsEqual": material_equal,
        "exactSourcePreservation": raw_equal and material_equal and matches["imageBytes"] and matches["meshInstancesAndRestTransforms"],
        "reorderOnlyEquivalent": supported and all(matches.values()),
        "reorderProofSupported": supported,
        "note": "A reorder-only finding is not strict buffer parity and never clears deformation or motion quality."}
    save(Path(args.out) / "fingerprints.json", report)
    save(Path(args.out) / "comparison.json", answer)
    print(json.dumps(answer, indent=2))


def measure(args):
    out = Path(args.out)
    path = Path(args.glb).resolve()
    source_hash = digest(path.read_bytes())
    rig = rigmod.read_rig(path)
    if rig.structural_failure:
        raise ValueError(rig.structural_failure)
    landmarks = json.loads(Path(args.landmarks).read_text())
    if args.rate < 120:
        raise ValueError("The review contract requires a sample rate of at least 120 Hz")
    max_duration = max((clip.duration for clip in rig.clips), default=0)
    sample_count = max(2, math.ceil(max_duration * args.rate) + 1)
    sampled = rigmod.sample_clips(rig, landmarks, sample_count=sample_count, figure_height=args.height)
    report = features.report(sampled)
    coverage = {"fileSha256": source_hash, "minimumRequestedHz": args.rate,
        "clips": [{"name": c["sourceName"], "duration": c["duration"], "samples": len(c["sampleTimes"]),
                  "effectiveHz": (len(c["sampleTimes"])-1)/c["duration"]} for c in sampled["clips"]],
        "actualScope": "Upstream TRS interpolation and world positions of six declared joints; scale and endpoint rotation-return measurements",
        "untested": ["Surface contact/sole penetration", "Foot sliding/stance", "Knee and ankle tracking",
            "Skin deformation and self-intersection", "Whole-rig motion", "Rendered visual quality", "Loop velocity continuity"],
        "stance": "Not inferred; upstream deliberately omits it"}
    save(out / "sampled-clips.json", sampled)
    save(out / "clip-features.json", report)
    save(out / "sampling-coverage.json", coverage)
    save(out / "rig-inventory.json", rig.to_dict())
    if digest(path.read_bytes()) != source_hash:
        raise RuntimeError("Input bytes changed during sampling")
    print(json.dumps(coverage, indent=2))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    subs = p.add_subparsers(dest="command", required=True)
    f = subs.add_parser("freeze")
    f.add_argument("glb")
    f.add_argument("--out", required=True)
    f.set_defaults(func=freeze)
    c = subs.add_parser("compare")
    c.add_argument("glb")
    c.add_argument("--source-evidence", required=True)
    c.add_argument("--out", required=True)
    c.set_defaults(func=compare)
    m = subs.add_parser("measure")
    m.add_argument("glb")
    m.add_argument("--landmarks", required=True)
    m.add_argument("--rate", type=float, default=120)
    m.add_argument("--height", type=float)
    m.add_argument("--out", required=True)
    m.set_defaults(func=measure)
    args = p.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Transfer a Meshy skin onto the exact preserved Character 1 surface.

This bounded adapter requires ordered triangle-corner correspondence. It never
uses a broad nearest-neighbour transfer for a rendered vertex. Original mesh
attributes, index bytes, PNGs and material metadata remain byte-for-byte intact.
The sixteen source vertices that have no triangle references remain unused.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
from pathlib import Path
import struct

import numpy as np
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation


ROOT = Path(__file__).resolve().parents[1]
EXPECTED_SOURCE = "639be377fe8d492370ff1e636ede6003f72b412addcdd769776f20c485b3b5e4"
DTYPES = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
POSITION_TOLERANCE_M = 2.0e-7
REST_TOLERANCE_M = 1.0e-6


def sha(data):
    return hashlib.sha256(data).hexdigest()


class GLB:
    def __init__(self, path):
        self.path = Path(path).resolve()
        self.raw = self.path.read_bytes()
        magic, version, size = struct.unpack_from("<III", self.raw)
        assert (magic, version, size) == (0x46546C67, 2, len(self.raw))
        chunks = {}
        cursor = 12
        while cursor < size:
            length, kind = struct.unpack_from("<II", self.raw, cursor)
            cursor += 8
            assert kind not in chunks and cursor + length <= size
            chunks[kind] = self.raw[cursor:cursor + length]
            cursor += length
        assert cursor == size
        self.doc = json.loads(chunks[0x4E4F534A])
        self.binary = chunks[0x004E4942]
        assert len(self.doc["buffers"]) == 1 and "uri" not in self.doc["buffers"][0]
        assert self.doc["buffers"][0]["byteLength"] <= len(self.binary)

    def array(self, index):
        a = self.doc["accessors"][index]
        assert "sparse" not in a and not a.get("normalized", False)
        v = self.doc["bufferViews"][a["bufferView"]]
        assert v.get("buffer", 0) == 0
        dtype, width = np.dtype(DTYPES[a["componentType"]]), WIDTHS[a["type"]]
        offset = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = v.get("byteStride", width * dtype.itemsize)
        assert offset + (a["count"] - 1) * stride + width * dtype.itemsize <= len(self.binary)
        return np.ndarray((a["count"], width), dtype=dtype, buffer=self.binary,
                          offset=offset, strides=(stride, dtype.itemsize)).copy()

    def packed(self, index):
        return self.array(index).tobytes()


def primitive(glb):
    assert len(glb.doc["meshes"]) == 1
    assert len(glb.doc["meshes"][0]["primitives"]) == 1
    p = glb.doc["meshes"][0]["primitives"][0]
    assert p.get("mode", 4) == 4 and not p.get("targets")
    return p


def local(node):
    if "matrix" in node:
        return np.asarray(node["matrix"], float).reshape(4, 4).T
    m = np.eye(4)
    m[:3, :3] = Rotation.from_quat(node.get("rotation", [0, 0, 0, 1])).as_matrix() @ np.diag(node.get("scale", [1, 1, 1]))
    m[:3, 3] = node.get("translation", [0, 0, 0])
    return m


def worlds(doc, overrides=None):
    nodes, parents = doc["nodes"], {}
    for i, n in enumerate(nodes):
        for c in n.get("children", []):
            assert c not in parents and c != i
            parents[c] = i
    result, visiting = {}, set()

    def walk(i):
        if i in result:
            return result[i]
        assert i not in visiting
        visiting.add(i)
        n = copy.deepcopy(nodes[i])
        n.update((overrides or {}).get(i, {}))
        m = local(n)
        result[i] = walk(parents[i]) @ m if i in parents else m
        visiting.remove(i)
        return result[i]

    return np.stack([walk(i) for i in range(len(nodes))])


def skin_points(glb, positions=None, overrides=None):
    p, doc = primitive(glb), glb.doc
    skin = doc["skins"][0]
    positions = glb.array(p["attributes"]["POSITION"]).astype(float) if positions is None else positions
    joints = glb.array(p["attributes"]["JOINTS_0"])
    weights = glb.array(p["attributes"]["WEIGHTS_0"]).astype(float)
    ibms = glb.array(skin["inverseBindMatrices"]).astype(float).reshape(-1, 4, 4).transpose(0, 2, 1)
    matrices = worlds(doc, overrides)[skin["joints"]] @ ibms
    hp = np.c_[positions, np.ones(len(positions))]
    result = sum(np.einsum("nij,nj->ni", matrices[joints[:, k]], hp) * weights[:, k, None] for k in range(4))
    return result[:, :3], matrices


def append_accessor(doc, binary, data, descriptor, target=None):
    while len(binary) % 4:
        binary.append(0)
    vi = len(doc["bufferViews"])
    view = {"buffer": 0, "byteOffset": len(binary), "byteLength": len(data)}
    if target is not None:
        view["target"] = target
    doc["bufferViews"].append(view)
    binary.extend(data)
    acc = copy.deepcopy(descriptor)
    acc.pop("byteOffset", None)
    acc.pop("sparse", None)
    acc["bufferView"] = vi
    index = len(doc["accessors"])
    doc["accessors"].append(acc)
    return index


def write_glb(path, doc, binary):
    doc["buffers"] = [{"byteLength": len(binary)}]
    j = json.dumps(doc, separators=(",", ":"), allow_nan=False).encode()
    j += b" " * (-len(j) % 4)
    data = bytes(binary) + b"\0" * (-len(binary) % 4)
    raw = (struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(data)) +
           struct.pack("<II", len(j), 0x4E4F534A) + j +
           struct.pack("<II", len(data), 0x004E4942) + data)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(raw)


def sample_animation(glb, animation, time):
    overrides = {}
    for channel in animation["channels"]:
        sampler = animation["samplers"][channel["sampler"]]
        assert sampler.get("interpolation", "LINEAR") in ("LINEAR", "STEP")
        times = glb.array(sampler["input"]).ravel().astype(float)
        values = glb.array(sampler["output"]).astype(float)
        assert len(times) == len(values) and np.all(np.diff(times) > 0)
        k = max(0, min(len(times) - 1, int(np.searchsorted(times, time, side="right")) - 1))
        v = values[k]
        if k < len(times) - 1 and time > times[k] and sampler.get("interpolation", "LINEAR") != "STEP":
            a = float((time - times[k]) / (times[k + 1] - times[k]))
            if channel["target"]["path"] == "rotation":
                v0, v1 = v / np.linalg.norm(v), values[k + 1] / np.linalg.norm(values[k + 1])
                dot = float(np.dot(v0, v1))
                if dot < 0:
                    v1, dot = -v1, -dot
                if dot > .9995:
                    v = (1 - a) * v0 + a * v1
                    v /= np.linalg.norm(v)
                else:
                    theta = np.arccos(np.clip(dot, -1, 1))
                    v = (np.sin((1 - a) * theta) * v0 + np.sin(a * theta) * v1) / np.sin(theta)
            else:
                v = (1 - a) * v + a * values[k + 1]
        overrides.setdefault(channel["target"]["node"], {})[channel["target"]["path"]] = v.tolist()
    return overrides


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    base = ROOT / "meshy_output/havenline-character-copy"
    parser.add_argument("--source", type=Path, default=ROOT / "source_assets/repo_Character1Fresh.glb")
    parser.add_argument("--rig", type=Path, default=base / "raw_meshy/rigged_character.glb")
    parser.add_argument("--walk", type=Path, default=base / "raw_meshy/walking_glb.glb")
    parser.add_argument("--run", type=Path, default=base / "raw_meshy/running_glb.glb")
    parser.add_argument("--output", type=Path, default=base / "candidate/Havenline-Character1-Meshy-Img2-Copy.glb")
    args = parser.parse_args()
    assert not args.output.exists(), "Choose a new output; existing candidates are never overwritten"
    source, rig = GLB(args.source), GLB(args.rig)
    clips = [GLB(args.walk), GLB(args.run)]
    assert sha(source.raw) == EXPECTED_SOURCE
    sp, rp = primitive(source), primitive(rig)
    sattr, rattr = sp["attributes"], rp["attributes"]
    source_positions = source.array(sattr["POSITION"]).astype(float)
    rig_positions = rig.array(rattr["POSITION"]).astype(float)
    source_uv, rig_uv = source.array(sattr["TEXCOORD_0"]), rig.array(rattr["TEXCOORD_0"])
    indices = source.array(sp["indices"]).ravel()
    rig_indices = rig.array(rp["indices"]).ravel()
    assert len(indices) == len(rig_indices) and len(indices) % 3 == 0
    # No face sorting or arbitrary near-surface assignment: preserve corner order.
    delta = np.median(rig_positions[rig_indices] - source_positions[indices], axis=0)
    corner_error = np.linalg.norm(rig_positions[rig_indices] - source_positions[indices] - delta, axis=1)
    assert np.max(corner_error) <= POSITION_TOLERANCE_M
    donors = [set() for _ in source_positions]
    for si, ri in zip(indices, rig_indices):
        donors[int(si)].add(int(ri))
    raw_joints = rig.array(rattr["JOINTS_0"])
    raw_weights = rig.array(rattr["WEIGHTS_0"])
    mapping = np.empty(len(source_positions), np.int64)
    unused, split = [], []
    tree = cKDTree(rig_positions)
    for si, choices in enumerate(donors):
        if not choices:
            near = tree.query_ball_point(source_positions[si] + delta, POSITION_TOLERANCE_M)
            assert near, f"No precise colocated donor for unused source vertex {si}"
            choices = set(near)
            unused.append({"source_vertex": si, "donor_vertices": sorted(choices), "still_unreferenced": True})
        elif len(choices) > 1:
            split.append({"source_vertex": si, "donor_vertices": sorted(choices)})
        ordered = np.asarray(sorted(choices), np.int64)
        # Multiple donor vertices at one source corner must yield exactly one skin.
        assert np.all(raw_joints[ordered] == raw_joints[ordered[0]])
        assert np.all(raw_weights[ordered] == raw_weights[ordered[0]])
        # UV selects a consistent seam representative, only after exact skin agreement.
        distances = np.linalg.norm(rig_uv[ordered].astype(float) - source_uv[si], axis=1)
        mapping[si] = ordered[int(np.argmin(distances))]
    assert set(np.unique(indices)).isdisjoint(x["source_vertex"] for x in unused)
    mapping_error = np.linalg.norm(rig_positions[mapping] - source_positions - delta, axis=1)
    assert mapping_error.max() <= POSITION_TOLERANCE_M
    joints, weights = raw_joints[mapping], raw_weights[mapping]
    assert np.isfinite(weights).all() and weights.min() >= 0 and weights.max() <= 1
    assert np.max(np.abs(weights.sum(axis=1) - 1)) < 1e-6
    assert joints.max() < len(rig.doc["skins"][0]["joints"])

    doc, binary = copy.deepcopy(source.doc), bytearray(source.binary)
    original_binary_length = len(binary)
    doc["asset"]["generator"] = "Havenline preserving Meshy skin adapter; exact original surface payload"
    doc["nodes"] = copy.deepcopy(rig.doc["nodes"])
    doc["scenes"] = copy.deepcopy(rig.doc["scenes"])
    doc["scene"] = rig.doc.get("scene", 0)
    doc["skins"] = copy.deepcopy(rig.doc["skins"])
    doc["animations"] = []
    mesh_nodes = [i for i, n in enumerate(doc["nodes"]) if n.get("mesh") == 0]
    assert mesh_nodes == [28] and doc["scenes"][0]["nodes"] == [29]
    assert np.array_equal(local(doc["nodes"][29]), np.eye(4))
    assert np.array_equal(local(doc["nodes"][28]), np.eye(4))
    assert doc["nodes"][29]["children"] == [28, 27]
    alignment_index = len(doc["nodes"])
    doc["nodes"].append({"name": "Meshy_Source_Centering_Alignment", "translation": (-delta).tolist(), "children": [27]})
    doc["nodes"][29]["children"] = [28, alignment_index]
    p = doc["meshes"][0]["primitives"][0]
    p["attributes"] = {k: v for k, v in sattr.items() if not k.startswith(("JOINTS_", "WEIGHTS_"))}
    joint_component_type = rig.doc["accessors"][rattr["JOINTS_0"]]["componentType"]
    assert joint_component_type in (5121, 5123)
    p["attributes"]["JOINTS_0"] = append_accessor(doc, binary, joints.tobytes(), {"componentType": joint_component_type, "count": len(joints), "type": "VEC4"}, 34962)
    p["attributes"]["WEIGHTS_0"] = append_accessor(doc, binary, weights.tobytes(), {"componentType": 5126, "count": len(weights), "type": "VEC4"}, 34962)
    assert weights.dtype == np.dtype("<f4")
    raw_ibm = rig.array(rig.doc["skins"][0]["inverseBindMatrices"]).astype(float).reshape(-1, 4, 4).transpose(0, 2, 1)
    shift = np.eye(4)
    shift[:3, 3] = delta
    adjusted_ibm = (raw_ibm @ shift).transpose(0, 2, 1).astype("<f4")
    doc["skins"][0]["inverseBindMatrices"] = append_accessor(doc, binary, adjusted_ibm.tobytes(), {"componentType": 5126, "count": len(raw_ibm), "type": "MAT4"})
    clip_receipts = []
    for clip in clips:
        assert clip.doc["nodes"] == rig.doc["nodes"]
        assert clip.doc["skins"][0]["joints"] == rig.doc["skins"][0]["joints"]
        assert np.array_equal(clip.array(clip.doc["skins"][0]["inverseBindMatrices"]), rig.array(rig.doc["skins"][0]["inverseBindMatrices"]))
        cp = primitive(clip)
        for semantic in rattr:
            assert np.array_equal(clip.array(cp["attributes"][semantic]), rig.array(rattr[semantic]))
        assert np.array_equal(clip.array(cp["indices"]), rig.array(rp["indices"]))
        assert len(clip.doc.get("animations", [])) == 1
        animation = copy.deepcopy(clip.doc["animations"][0])
        accessors = {}
        for sampler in animation["samplers"]:
            for key in ("input", "output"):
                old = sampler[key]
                if old not in accessors:
                    accessors[old] = append_accessor(doc, binary, clip.packed(old), clip.doc["accessors"][old])
                sampler[key] = accessors[old]
        assert all(c["target"]["node"] in doc["skins"][0]["joints"] for c in animation["channels"])
        doc["animations"].append(animation)
        clip_receipts.append({"source": str(clip.path), "source_sha256": sha(clip.raw), "name": animation["name"], "sampler_count": len(animation["samplers"]), "channel_count": len(animation["channels"]), "accessor_map": {str(k): v for k, v in accessors.items()}})

    temporary = args.output.with_suffix(".validating.glb")
    assert not temporary.exists()
    write_glb(temporary, doc, binary)
    candidate = GLB(temporary)
    assert candidate.binary[:original_binary_length] == source.binary
    preservation = {}
    for semantic, ai in sattr.items():
        if semantic.startswith(("JOINTS_", "WEIGHTS_")):
            continue
        ci = primitive(candidate)["attributes"][semantic]
        assert candidate.packed(ci) == source.packed(ai)
        preservation[semantic] = {"bytes_identical": True, "sha256": sha(source.packed(ai)), "count": source.doc["accessors"][ai]["count"]}
    assert candidate.packed(primitive(candidate)["indices"]) == source.packed(sp["indices"])
    preservation["INDICES"] = {"bytes_identical": True, "sha256": sha(source.packed(sp["indices"])), "count": len(indices)}
    assert all(candidate.doc.get(k) == source.doc.get(k) for k in ("images", "materials", "textures", "samplers"))
    assert np.array_equal(worlds(candidate.doc)[28], worlds(source.doc)[50])
    rest, _ = skin_points(candidate)
    rest_error = np.linalg.norm(rest - source_positions, axis=1)
    assert rest_error.max() < REST_TOLERANCE_M
    motion_checks = []
    for ci, clip in enumerate(clips):
        original_anim, copied_anim = clip.doc["animations"][0], candidate.doc["animations"][ci]
        assert original_anim["channels"] == copied_anim["channels"]
        for a, b in zip(original_anim["samplers"], copied_anim["samplers"]):
            assert a.get("interpolation", "LINEAR") == b.get("interpolation", "LINEAR")
            assert clip.packed(a["input"]) == candidate.packed(b["input"])
            assert clip.packed(a["output"]) == candidate.packed(b["output"])
        end = max(float(clip.array(a["input"]).max()) for a in original_anim["samplers"])
        times = np.unique(np.r_[np.arange(0, end, 1 / 120), end, *[clip.array(a["input"]).ravel() for a in original_anim["samplers"]]])
        max_matrix_error, max_surface_error = 0.0, 0.0
        # Matrix proof at 120 Hz plus every original key; full surface at eight phases.
        neg_shift = np.eye(4)
        neg_shift[:3, 3] = -delta
        ib_new = candidate.array(candidate.doc["skins"][0]["inverseBindMatrices"]).astype(float).reshape(-1, 4, 4).transpose(0, 2, 1)
        for time in times:
            ov = sample_animation(clip, original_anim, float(time))
            raw_m = worlds(clip.doc, ov)[clip.doc["skins"][0]["joints"]] @ raw_ibm
            new_m = worlds(candidate.doc, ov)[candidate.doc["skins"][0]["joints"]] @ ib_new
            max_matrix_error = max(max_matrix_error, float(np.abs(new_m - neg_shift @ raw_m @ shift).max()))
        for time in np.linspace(0, end, 9):
            ov = sample_animation(clip, original_anim, float(time))
            raw_surface, _ = skin_points(clip, overrides=ov)
            new_surface, _ = skin_points(candidate, overrides=ov)
            error = np.linalg.norm(new_surface - (raw_surface[mapping] - delta), axis=1)
            max_surface_error = max(max_surface_error, float(error.max()))
        assert max_matrix_error < 5e-7 and max_surface_error < 1e-6
        motion_checks.append({"name": original_anim["name"], "duration_seconds": end, "matrices_checked_samples": len(times), "sample_rate_hz": 120, "includes_all_keys": True, "full_surface_phases": 9, "max_matrix_transfer_error": max_matrix_error, "max_surface_transfer_error_m": max_surface_error, "animation_accessor_bytes_identical": True})

    # Only publish after all structural, exact-payload and bind/motion checks pass.
    temporary.rename(args.output)
    report = {"kind": "havenline-preserving-meshy-skin-v1", "status": "STRUCTURAL_AND_PRESERVATION_PASS_VISUAL_REVIEW_REQUIRED", "source": str(source.path), "source_sha256": sha(source.raw), "raw_rig": str(rig.path), "raw_rig_sha256": sha(rig.raw), "candidate": str(args.output.resolve()), "candidate_sha256": sha(args.output.read_bytes()), "candidate_bytes": args.output.stat().st_size, "original_binary_payload_preserved_bytes": original_binary_length, "vertex_count": len(source_positions), "triangles": len(indices) // 3, "joint_count": len(doc["skins"][0]["joints"]), "source_to_raw_translation_m": delta.tolist(), "max_ordered_corner_residual_m": float(corner_error.max()), "max_mapping_residual_m": float(mapping_error.max()), "rendered_vertex_mapping": "Unchanged ordered triangle corners; all split donor weights agree exactly", "referenced_source_vertices": len(np.unique(indices)), "split_source_vertices": split, "unused_source_vertices": unused, "mapping": mapping.tolist(), "preservation": preservation, "materials_images_textures_samplers_metadata_identical": True, "mesh_node_world_transform_identical": True, "bind_alignment": {"formula": "G_candidate=T(-d)*G_raw; IBM_candidate=IBM_raw*T(d); world=P_original at bind within float32 residual", "alignment_node": alignment_index, "applies_to": "Only joint subtree beneath identity Armature parent; mesh node remains identity", "max_rest_surface_error_m": float(rest_error.max()), "rest_tolerance_m": REST_TOLERANCE_M}, "clips": clip_receipts, "motion_transfer_checks": motion_checks, "limitations": ["A valid preserving export does not establish animation quality, joint coverage suitability, contact, collisions or game integration.", "The new skin has 28 Meshy joints; original 64-joint control/attachment semantics are not retained by this separate trial rig.", "Original unused binary data is retained for exact surface-byte custody but has no active old skin or old animation references."]}
    report_path = args.output.with_suffix(".preservation.json")
    report_path.write_text(json.dumps(report, indent=2, allow_nan=False) + "\n")
    print(json.dumps({k: report[k] for k in ("status", "candidate", "candidate_sha256", "candidate_bytes", "vertex_count", "triangles", "joint_count", "max_ordered_corner_residual_m", "bind_alignment", "motion_transfer_checks")}, indent=2))


if __name__ == "__main__":
    main()

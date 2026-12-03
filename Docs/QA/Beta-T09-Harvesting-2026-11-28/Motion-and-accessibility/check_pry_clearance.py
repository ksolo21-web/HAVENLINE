"""Measure unintended pry intersections in the live 120 Hz salvage samples."""
from pathlib import Path
import ctypes
import gzip
import json
import os
import struct

import numpy as np

root = Path(__file__).resolve().parent
assets = Path(os.getenv("HLC_PRY_ASSETS", str(root.parent/"t09-sightline/proj/assets")))
capture = Path(os.getenv("HLC_PRY_POSES",str(root/"pry-pose-data")))
library = ctypes.CDLL("/dev/shm/t09-fuel/critic/cross.so")
pointer = np.ctypeslib.ndpointer(dtype=np.float64, ndim=3, flags="C_CONTIGUOUS")
library.pairs.argtypes = [pointer, ctypes.c_int, pointer, ctypes.c_int]
library.pairs.restype = ctypes.c_int

class Mesh:
    def __init__(self, path):
        raw = path.read_bytes()
        size = struct.unpack_from("<I", raw, 12)[0]
        self.gltf = json.loads(raw[20:20+size])
        self.data = raw[28+size:]
        mesh, = self.gltf["meshes"]
        self.primitive, = mesh["primitives"]
        self.indices = self.access(self.primitive["indices"]).reshape(-1, 3)

    def access(self, number):
        row = self.gltf["accessors"][number]
        chunk = self.gltf["bufferViews"][row["bufferView"]]
        dtype = {5126:"<f4", 5123:"<u2", 5125:"<u4", 5121:"u1"}[row["componentType"]]
        width = {"SCALAR":1, "VEC3":3, "VEC4":4, "MAT4":16}[row["type"]]
        itemsize = np.dtype(dtype).itemsize
        start = row.get("byteOffset",0) + chunk.get("byteOffset",0)
        return np.ndarray((row["count"], width), dtype, self.data, start,
                          strides=(chunk.get("byteStride", itemsize*width), itemsize))

    def attribute(self, name):
        return self.access(self.primitive["attributes"][name])

    def positions(self):
        p = self.attribute("POSITION")
        return np.c_[p, np.ones(len(p))]

def crossing(tool_faces, body_faces):
    if not len(body_faces):
        return 0
    low = tool_faces.min(axis=(0,1))
    high = tool_faces.max(axis=(0,1))
    near = np.all((body_faces.min(1)<=high) & (body_faces.max(1)>=low), axis=1)
    if not np.any(near):
        return 0
    a = np.ascontiguousarray(tool_faces, dtype="float64")
    b = np.ascontiguousarray(body_faces[near], dtype="float64")
    return int(library.pairs(a,len(a),b,len(b)))

tool = Mesh(assets/"fuel_salvage/pry.glb")
tool_points = tool.positions()
output = {}
for number in map(int, os.getenv("HLC_PRY_ROLES","1,2,3,4").split(",")):
    name = "Character1Fresh" if number == 1 else f"Character{number}Compact"
    body = Mesh(assets/f"characters/{name}.glb")
    joints = body.attribute("JOINTS_0")
    weights = body.attribute("WEIGHTS_0")
    skin, = body.gltf["skins"]
    bones = [body.gltf["nodes"][i]["name"] for i in skin["joints"]]
    inverse = body.access(skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
    rest = np.einsum("nkij,nj->nki",inverse[joints],body.positions()) * weights[:,:,None]
    capture_order = json.loads((capture/f"bones-{number}.json").read_text())
    pose_file = capture / f"poses-{number}.f32"
    raw_poses = pose_file.read_bytes() if pose_file.exists() else gzip.decompress(pose_file.with_suffix(".f32.gz").read_bytes())
    samples = np.frombuffer(raw_poses, "<f4").reshape(-1, 2 + 12 * (len(capture_order)+1))
    bind_order = [capture_order.index(bone) for bone in bones]+[len(capture_order)]
    bounds = samples[:,2:].reshape(-1,len(capture_order)+1,4,3).transpose(0,1,3,2)[:,bind_order]
    # Dominant weights group solid surfaces. Gripping fingers intentionally wrap the handle.
    groups = {
        "head": lambda bone: bone.startswith(("Neck","Head")),
        "trunk": lambda bone: bone.startswith(("Pelvis","Spine","Chest")),
        "legs": lambda bone: bone.startswith(("Thigh","Shin","Foot","Toe")),
        "left_arm_and_hand": lambda bone: bone.endswith(".L") and bone.startswith(("Clavicle","UpperArm","Forearm","Hand","Thumb","Index","Middle","Ring","Little")),
        "right_upper_arm": lambda bone: bone in ("UpperArm.R","Clavicle.R"),
        "right_forearm": lambda bone: bone=="Forearm.R",
    }
    faces = {}
    for part, contains in groups.items():
        portion = (weights * np.array([contains(bone) for bone in bones])[joints]).sum(1)
        faces[part] = body.indices[np.all(portion[body.indices] > .58, axis=1)]
    assert all(map(len,faces.values()))
    hand_bones = np.array([bone.endswith(".R") and bone.startswith(("Hand","Thumb","Index","Middle","Ring","Little")) for bone in bones])
    hand_weights = (weights * hand_bones[joints]).sum(1)
    palm_faces = body.indices[np.all(hand_weights[body.indices] > .58,axis=1)]
    handle_y = float(os.getenv("HLC_PRY_GRIP","-.38"))
    handle = np.any(np.abs(tool_points[tool.indices,1] - handle_y) < .16,axis=1)
    has_glove_contact = 0
    glove_min_distance = []
    data = []
    for metadata, pose in zip(samples[:,:2],bounds,strict=True):
        actor = np.einsum("nkij,nkj->ni",pose[:-1][joints],rest)
        metal = (tool_points @ pose[-1].T)[tool.indices]
        crossed = {part:crossing(metal,actor[subset]) for part,subset in faces.items()}
        has_glove_contact += crossing(metal[handle],actor[palm_faces]) > 0
        sleeve_axis = pose[-1][:,1]
        sleeve_axis = sleeve_axis / np.linalg.norm(sleeve_axis)
        palm = pose[-1] @ np.array([0.,handle_y,0.,1.])
        glove = actor[np.unique(palm_faces)] - palm
        inside = np.abs(glove @ sleeve_axis) < .15
        radial = np.linalg.norm(glove - (glove@sleeve_axis)[:,None]*sleeve_axis,axis=1)
        glove_min_distance.append(float(np.min(radial[inside])) if np.any(inside) else None)
        data.append({"tick":int(metadata[0]),"cycle_second":float(metadata[1]),**crossed})
    tally = {part:sum(row[part]>0 for row in data) for part in faces}
    output[str(number)] = {"candidate_model":name,"tick_hz":120,"samples":len(data),"triangles_by_part":{k:len(v) for k,v in faces.items()},
                           "samples_with_crossings":tally,"grip_glove_mesh_contacts":int(has_glove_contact),
                           "max_min_grip_axis_distance_m":max((v for v in glove_min_distance if v is not None),default=None),"nonzero":[r for r in data if any(r[p] for p in faces)]}
    print(number,len(data),tally,"glove",has_glove_contact,flush=True)
    Path(os.getenv("HLC_PRY_CLEARANCE",str(root/"Pry-clearance.json"))).write_text(json.dumps(output,indent=2)+"\n")

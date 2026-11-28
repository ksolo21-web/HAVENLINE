"""Refine Havenline's authored bank pines into tapered matte snow shelves."""
import argparse
import json
from pathlib import Path
import struct

import numpy as np


def read_asset(path):
    data = path.read_bytes()
    tag, version, length, header_len, header_tag = struct.unpack_from("<4s4I", data)
    assert (tag, version, length, header_tag) == (b"glTF", 2, len(data), 0x4E4F534A)
    offset = 20 + header_len
    size, body_tag = struct.unpack_from("<II", data, offset)
    assert body_tag == 0x004E4942 and len(data) == offset + 8 + size
    doc = json.loads(data[20:offset])
    views = [data[offset + 8 + view.get("byteOffset", 0):offset + 8 + view.get("byteOffset", 0) + view["byteLength"]]
             for view in doc["bufferViews"]]
    return doc, views


def write_asset(path, doc, views):
    body = bytearray()
    for view, data in zip(doc["bufferViews"], views):
        body.extend(b"\x00" * (-len(body) % 4))
        view["byteOffset"] = len(body)
        view["byteLength"] = len(data)
        body.extend(data)
    body.extend(b"\x00" * (-len(body) % 4))
    doc["buffers"][0]["byteLength"] = len(body)
    header = json.dumps(doc, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    path.write_bytes(struct.pack("<4s4I", b"glTF", 2, len(body) + len(header) + 28, len(header), 0x4E4F534A)
        + header + struct.pack("<II", len(body), 0x004E4942) + body)


def vertex_data(doc, views, primitive, attribute, channels):
    desc = doc["accessors"][primitive["attributes"][attribute]]
    assert desc.get("byteOffset", 0) == 0 and desc["componentType"] == 5126
    return np.frombuffer(views[desc["bufferView"]], dtype="<f4").reshape(3, -1, 121, channels).copy()


def write_data(doc, views, accessor, values):
    desc = doc["accessors"][accessor]
    assert desc.get("byteOffset", 0) == 0
    views[desc["bufferView"]] = values.tobytes()
    desc["count"] = len(values)
    if "min" in desc:
        desc["min"] = np.atleast_1d(values.min(axis=0)).tolist()
        desc["max"] = np.atleast_1d(values.max(axis=0)).tolist()


def direction(array):
    return array / np.maximum(np.linalg.norm(array, axis=-1, keepdims=True), 1e-8)


def cold_shelf(existing, tier, variant, strength, cutouts=1.0):
    center = np.mean(existing[:-1, [0, 2]], axis=0)
    offsets = existing[:, [0, 2]] - center
    radius = np.linalg.norm(offsets, axis=1)
    angle = np.arctan2(offsets[:, 1], offsets[:, 0])
    # Wider, angular snow shelves with irregular notches across the original eave.
    # The shared seam remains one contour for the crown and the shaded underside.
    lobes = 7 if variant != 1 else 8
    phase = (angle * lobes / (2 * np.pi) + variant * .18 + tier * .24 + .5) % 1 - .5
    notch = np.maximum(0.0, 1.0 - np.abs(phase) / .135) * cutouts
    xz = center + direction(offsets) * (np.median(radius) *
        (1.0 + .029 * np.cos(angle * 3 + variant) + .022 * np.cos(angle * 2 - tier) - .077 * notch))[:, None]
    outline = existing.copy()
    outline[:, [0, 2]] = existing[:, [0, 2]] * (1-strength) + xz * strength
    # Preserve the original maximum radius used by world spacing and fall clearance.
    old_radius = np.linalg.norm(existing[:, [0, 2]], axis=1).max()
    outline[:, [0, 2]] *= old_radius / np.linalg.norm(outline[:, [0, 2]], axis=1).max()
    outline[:, 1] = existing[:, 1] * (1-strength) + (
        np.median(existing[:, 1]) + .018 * np.cos(angle * 3 - tier) + (.16 + .023 * tier) * notch) * strength
    outline[-1] = outline[0]
    return outline


def faces_for(rings, steps, underside):
    triangles = []
    row_size = steps+1
    for tier in range(3):
        for row in range(rings-1):
            a0 = row_size*(tier*rings+row)
            b0 = a0+row_size
            for v in range(steps):
                a,b = a0+v,b0+v
                if underside:
                    triangles.append((a,b,a+1))
                    if row < rings-2:
                        triangles.append((a+1,b,b+1))
                else:
                    if row > 0:
                        triangles.append((a,b,a+1))
                    triangles.append((a+1,b,b+1))
    return np.array(triangles,dtype="<u2")


def normals_for(positions, triangles, underside):
    points = positions.reshape(-1,3)
    corners = points[triangles]
    face_normals = np.cross(corners[:,1]-corners[:,0],corners[:,2]-corners[:,0])
    normals = np.zeros_like(points)
    np.add.at(normals,triangles.flatten(),np.repeat(face_normals,3,axis=0))
    normals = normals.reshape(positions.shape)
    merged = normals[:,:,0] + normals[:,:,-1]
    normals[:,:,0] = normals[:,:,-1] = merged
    tip = -1 if underside else 0
    normals[:,tip] = normals[:,tip].sum(axis=1)[:,None]
    return direction(normals)


def rebuild(source,target,variant,strength):
    doc, views = read_asset(source)
    primitives = {doc["materials"][p["material"]]["name"]: p for p in doc["meshes"][0]["primitives"]}
    crown = vertex_data(doc,views,primitives["crown"],"POSITION",3)
    lip = vertex_data(doc,views,primitives["lip"],"POSITION",3)
    for tier,(cap,under) in enumerate(zip(crown,lip)):
        original = cap.copy()
        apex = cap[0,0].copy()
        shelf = cold_shelf(cap[-1],tier,variant,strength)
        smooth_shelf = cold_shelf(cap[-1],tier,variant,strength,cutouts=0.0)
        for ring in range(1,cap.shape[0]-1):
            fraction = ring/(cap.shape[0]-1)
            # Localize the angular branch tips near the eave so the
            # broad snow face reads as one unbroken plane from the camera.
            relief = np.clip((fraction - .64) / .36, 0, 1)**2
            face_edge = smooth_shelf + (shelf-smooth_shelf)*relief
            slope = apex + (face_edge-apex)*fraction
            # Keep a short sculpted shoulder beneath the tip, then let the
            # main face taper uninterrupted down to the distinct shelf.
            taper = strength*min(fraction*2.3,1.0)
            cap[ring] = original[ring]*(1-taper)+slope*taper
        cap[-1] = under[0] = shelf
        cap[:, -1] = cap[:, 0]
        inside = under[-1,0].copy()
        for ring in (1,2):
            frac = ring/3.0
            under[ring] = shelf*(1-frac)+inside*frac
            under[ring,:,1] -= .035*np.sin(np.pi*frac)
        under[:, -1] = under[:, 0]
    # Keep 60 azimuth steps for the tips at maximum pinch. Eliminate excess
    # rings in smooth sections while sampling the structural shelf at full spacing.
    angles = np.arange(0,121,2)
    result = {}
    for role,full,rows in [("crown",crown,[0,1,3,5,7,9,10,11]),("lip",lip,[0,1,3])]:
        primitive = primitives[role]
        positions = full[:,rows][:,:,angles]
        triangles = faces_for(len(rows),60,role=="lip")
        normal = normals_for(positions,triangles,role=="lip")
        if role == "crown":
            # Packed snow scatters light across the crown. Tilt the foliage
            # normals toward the sky while keeping the underside directional.
            # Return to the geometric normal at the eaves for darker ledges.
            profile = np.clip((9.8-np.asarray(rows))/4.,0.0,1.0)
            normal[:,:,:,1] += .29*profile[None,:,None]
            normal = direction(normal)
        tangent = vertex_data(doc,views,primitive,"TANGENT",4)[:,rows][:,:,angles]
        tangent[:,:,:,:3] = direction(tangent[:,:,:,:3] - (tangent[:,:,:,:3]*normal).sum(-1,keepdims=True)*normal)
        uv = vertex_data(doc,views,primitive,"TEXCOORD_0",2)[:,rows][:,:,angles]
        color = vertex_data(doc,views,primitive,"COLOR_0",4)[:,rows][:,:,angles]
        if role == "crown":
            # Strengthen the pale snow face and hold a dark blue shelf at each eave.
            for j,row in enumerate(rows):
                edge = np.clip((row-7.8)/3.2,0,1)
                base = np.array([.88,.92,.99])*(1-edge)+np.array([.32,.45,.65])*edge
                snow_levels = np.array([.91,.965,1.0])
                color[:,j,:,:3] = color[:,j,:,:3]*.19 + (base*snow_levels[:,None])[:,None,:]*.81
        for name,values in (("POSITION",positions),("NORMAL",normal),("TANGENT",tangent),("TEXCOORD_0",uv),("COLOR_0",color)):
            write_data(doc,views,primitive["attributes"][name],values.reshape(-1,values.shape[-1]).astype("<f4"))
        write_data(doc,views,primitive["indices"],triangles.reshape(-1))
        doc["accessors"][primitive["indices"]]["componentType"] = 5123
        result[role] = len(triangles)
    write_asset(target,doc,views)
    return result


if __name__ == "__main__":
    args=argparse.ArgumentParser()
    args.add_argument("source",type=Path)
    args.add_argument("output",type=Path)
    args.add_argument("--strength",type=float,default=.84)
    x=args.parse_args()
    x.output.mkdir(parents=True,exist_ok=True)
    for variant in range(1,4):
        name=f"bank_pine_{variant}.glb"
        print(name,rebuild(x.source/name,x.output/name,variant,x.strength))

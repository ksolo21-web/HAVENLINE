"""Blender read-only audit of actual imported cap corner normals and smooth flags."""
import hashlib
import json
from pathlib import Path
import struct
import sys

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def parse(path):
    b = Path(path).read_bytes()
    assert struct.unpack_from('<III', b) == (0x46546c67, 2, len(b))
    length = struct.unpack_from('<I', b, 12)[0]
    return json.loads(b[20:20+length]), b[28+length:]


def acc(doc, binary, index):
    a = doc['accessors'][index]; view = doc['bufferViews'][a['bufferView']]
    assert not a.get('normalized') and not a.get('sparse')
    dtype = np.dtype({5126:'<f4', 5123:'<u2', 5125:'<u4'}[a['componentType']])
    width = {'SCALAR':1, 'VEC3':3}[a['type']]
    return np.ndarray((a['count'], width), dtype=dtype, buffer=binary,
        offset=view.get('byteOffset', 0) + a.get('byteOffset', 0),
        strides=(view.get('byteStride', width*dtype.itemsize), dtype.itemsize)).copy()


def unit(a):
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-30)


def angles(a, b):
    return np.degrees(np.arccos(np.clip(np.sum(unit(a)*unit(b), axis=-1), -1, 1)))


def mesh_arrays(data, matrix_world):
    data.calc_loop_triangles()
    p = np.empty(len(data.vertices)*3, np.float32); data.vertices.foreach_get('co', p)
    p = p.reshape(-1, 3).astype(float)
    world = np.asarray(matrix_world)
    p = p @ world[:3,:3].T + world[:3,3]
    p = p[:,[0,2,1]] * [1,1,-1]
    loops = np.empty(len(data.loops), np.int32); data.loops.foreach_get('vertex_index', loops)
    corners = np.empty(len(data.corner_normals)*3, np.float32)
    data.corner_normals.foreach_get('vector', corners)
    corners = corners.reshape(-1, 3).astype(float) @ np.linalg.inv(world[:3,:3])
    corners = unit(corners[:,[0,2,1]] * [1,1,-1])
    smooth = np.empty(len(data.polygons), bool); data.polygons.foreach_get('use_smooth', smooth)
    counts = np.empty(len(data.polygons), np.int32); data.polygons.foreach_get('loop_total', counts)
    starts = np.empty(len(data.polygons), np.int32); data.polygons.foreach_get('loop_start', starts)
    assert np.all(counts == 3)
    face_loops = starts[:,None] + np.arange(3)
    return p, loops[face_loops], corners[face_loops], smooth


def main():
    args = sys.argv[sys.argv.index('--')+1:]
    source, out = Path(args[0]).resolve(), Path(args[1]).resolve()
    if out.exists():
        raise FileExistsError(out)
    expected_hash = '34bbed8127f6a7123f3ca900f3d0859c9620e5cf49b333f84a605bce19b21d80'
    assert sha(source) == expected_hash
    previous = ROOT / 'evidence/rig_v07/cap_uv_repair/v02/cap-uv-trial.glb'
    doc, binary = parse(source)
    primitive = doc['meshes'][0]['primitives'][0]
    pos = acc(doc, binary, primitive['attributes']['POSITION'])
    norm = acc(doc, binary, primitive['attributes']['NORMAL'])
    faces = acc(doc, binary, primitive['indices']).reshape(-1,3)
    old_doc, old_bin = parse(previous)
    old_norm = acc(old_doc, old_bin, old_doc['meshes'][0]['primitives'][0]['attributes']['NORMAL'])
    patch = np.load(ROOT / 'local_rig/hand_repair_append_arrays_v02.npz')
    cap_faces = len(faces)-len(patch['new_faces'])+np.flatnonzero(patch['new_face_is_inner_wall'])
    requested = np.array([184564,184578,184777,184844,185083,185111,185292,185311])
    assert np.isin(requested, cap_faces).all()
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    bpy.ops.import_scene.gltf(filepath=str(source))
    mesh = next(o for o in bpy.context.scene.objects if o.type == 'MESH')
    arm = next(o for o in bpy.context.scene.objects if o.type == 'ARMATURE')
    if arm.animation_data:
        arm.animation_data.action = None
        for track in arm.animation_data.nla_tracks:
            track.mute = True
    arm.data.pose_position = 'REST'
    for bone in arm.pose.bones:
        bone.matrix_basis.identity()
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    evaluated = mesh.evaluated_get(depsgraph)
    evaluated_mesh = evaluated.to_mesh()
    results = {}
    for label, data, world in [('imported_base', mesh.data, mesh.matrix_world),
                               ('evaluated_rest', evaluated_mesh, evaluated.matrix_world)]:
        p, f, n, smooth = mesh_arrays(data, world)
        assert f.shape == faces.shape
        difference = float(np.max(np.abs(p[f] - pos[faces].astype(float))))
        assert difference < 1e-6, 'Native triangle ordering/corner correspondence not established'
        error = angles(n[cap_faces], norm[faces[cap_faces]].astype(float))
        old_error = angles(n[cap_faces], old_norm[faces[cap_faces]].astype(float))
        tri = p[f[cap_faces]]
        geometric = unit(np.cross(tri[:,1]-tri[:,0], tri[:,2]-tri[:,0]))
        geom_error = angles(n[cap_faces], geometric[:,None,:])
        rows = []
        for face_id in requested:
            i = int(face_id)
            tri_i = p[f[i]]
            geom = unit(np.cross(tri_i[1]-tri_i[0], tri_i[2]-tri_i[0]))
            rows.append({'source_face_id':i, 'native_polygon_index':i,
                'source_accessor_rows':faces[i].tolist(), 'native_vertex_rows':f[i].tolist(),
                'use_smooth':bool(smooth[i]), 'corner_positions_gltf_m':tri_i.tolist(),
                'expected_new_corner_normals':unit(norm[faces[i]].astype(float)).tolist(),
                'imported_corner_normals':n[i].tolist(), 'geometric_face_normal':geom.tolist(),
                'angle_imported_to_expected_new_deg':angles(n[i], norm[faces[i]].astype(float)).tolist(),
                'angle_imported_to_old_cap_deg':angles(n[i], old_norm[faces[i]].astype(float)).tolist(),
                'angle_imported_to_geometric_face_deg':angles(n[i], geom[None,:]).tolist()})
        results[label] = {'all_triangle_corner_position_max_error_m':difference,
            'native_vertices':len(data.vertices), 'native_polygons':len(data.polygons),
            'has_custom_normals':bool(data.has_custom_normals),
            'normals_domain':data.normals_domain,
            'smooth_polygon_count':int(smooth.sum()), 'flat_polygon_count':int((~smooth).sum()),
            'cap_smooth_polygon_count':int(smooth[cap_faces].sum()),
            'cap_flat_polygon_count':int((~smooth[cap_faces]).sum()),
            'cap_corner_new_accessor_angle_quantiles_deg':np.quantile(error,[0,.5,.9,1]).tolist(),
            'cap_corner_old_accessor_angle_quantiles_deg':np.quantile(old_error,[0,.5,.9,1]).tolist(),
            'cap_corner_geometric_face_angle_quantiles_deg':np.quantile(geom_error,[0,.5,.9,1]).tolist(),
            'attributes':[{'name':a.name,'domain':a.domain,'data_type':a.data_type} for a in data.attributes],
            'requested_faces':rows}
    evaluated.to_mesh_clear()
    assert sha(source) == expected_hash
    result = {'status':'READ_ONLY_NATIVE_IMPORTED_NORMAL_OBSERVATIONS_NOT_QUALITY_APPROVAL',
        'source_sha256':expected_hash, 'previous_uv_only_sha256':sha(previous),
        'script_sha256':sha(__file__), 'blender_version':bpy.app.version_string,
        'import_operator':'bpy.ops.import_scene.gltf(filepath=source), same default import as native production renderer',
        'mesh_modifiers':[{'name':m.name,'type':m.type} for m in mesh.modifiers],
        'cap_triangle_count':len(cap_faces), 'results':results,
        'production_materials_modified':False,'source_unchanged':True,
        'quality_approval':'NOT_PROVIDED'}
    out.parent.mkdir(parents=True,exist_ok=True)
    out.write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({key:{k:v for k,v in value.items() if k not in ['requested_faces','attributes']} for key,value in results.items()},indent=2),flush=True)


main()

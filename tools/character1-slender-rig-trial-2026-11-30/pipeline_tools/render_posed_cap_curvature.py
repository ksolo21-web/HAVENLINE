"""Blender native views of immutable posed-only cap arrays.

Reuse the pinned native lighting/camera/material scene. Import no new motion;
static geometry is the actual supplied pose. No GLB or blend file is written.
"""
import ast
import hashlib
import json
import math
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
base_renderer = ROOT / 'local_rig/render_native_requests.py'
expected_renderer = '83280f8363c5cc3f69d4c49b07679bfd04dc21705ab83f4a361192556d3605bb'
assert hashlib.sha256(base_renderer.read_bytes()).hexdigest() == expected_renderer
argv = sys.argv[sys.argv.index('--') + 1:]
source, out, requests_path, diagnostic = map(lambda x: Path(x).resolve(), argv[:4])
if out.exists():
    raise FileExistsError('Keep prior native diagnostic views immutable')
requests = json.loads(requests_path.read_text())
tree = ast.parse(base_renderer.read_text())
setup = []
for node in tree.body:
    if isinstance(node, ast.For) and isinstance(node.target, ast.Name) and node.target.id == 'row':
        break
    setup.append(node)
else:
    raise RuntimeError('Pinned native setup boundary not found')
ns = {'__file__': str(base_renderer), '__name__': 'pinned_native_setup'}
exec(compile(ast.Module(body=setup, type_ignores=[]), str(base_renderer), 'exec'), ns)
scene, cam, camdata = ns['scene'], ns['cam'], ns['camdata']
imported_mesh = ns['mesh']
assert len(imported_mesh.data.materials) == 1
production = imported_mesh.data.materials[0]
imported_mesh.hide_render = True
ns['plane'].hide_render = True
neutral = bpy.data.materials.new('POSED_DIAGNOSTIC_Neutral')
neutral.use_nodes = True
shader = next(n for n in neutral.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
shader.inputs['Base Color'].default_value = (.18, .18, .18, 1)
shader.inputs['Roughness'].default_value = .8
shader.inputs['Metallic'].default_value = 0
shader.inputs['Specular IOR Level'].default_value = 0
manifest = {'status': 'POSED_ONLY_NATIVE_DIAGNOSTIC_NOT_A_RIG_OR_APPROVAL',
            'source_material_glb_sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
            'diagnostic_script_sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
            'same_native_scene_setup_sha256': expected_renderer,
            'requests_sha256': hashlib.sha256(requests_path.read_bytes()).hexdigest(),
            'construction_report_sha256': hashlib.sha256((diagnostic / 'construction-report.json').read_bytes()).hexdigest(),
            'blender': bpy.app.version_string, 'engine': scene.render.engine,
            'pose': {'source_clip': 'FingerProbe', 'seconds': 7.1, 'evaluation': 'Static frozen posed arrays; no imported action is applied to these diagnostic meshes.'},
            'cases': [], 'views': [], 'quality_approval': 'NOT_PROVIDED'}


def save_manifest():
    (out / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')


for variant in requests['diagnostic_case_order']:
    payload_path = diagnostic / (variant + '.npz')
    payload_hash = hashlib.sha256(payload_path.read_bytes()).hexdigest()
    with np.load(payload_path, allow_pickle=False) as a:
        p, n, uv, faces, capmask = [a[k] for k in ('positions', 'normals', 'uvs', 'faces', 'cap_face_mask')]
    coordinates = p[:, [0, 2, 1]] * np.array([1, -1, 1])
    normals = n[:, [0, 2, 1]] * np.array([1, -1, 1])
    data = bpy.data.meshes.new('POSED_DIAGNOSTIC_' + variant)
    data.from_pydata(coordinates.tolist(), [], faces.tolist())
    data.polygons.foreach_set('use_smooth', np.ones(len(faces), dtype=bool))
    layer = data.uv_layers.new(name='TEXCOORD_0')
    loop_uv = uv[faces.ravel()].copy()
    loop_uv[:, 1] = 1 - loop_uv[:, 1]
    layer.data.foreach_set('uv', loop_uv.ravel())
    data.normals_split_custom_set_from_vertices(normals.tolist())
    data.update()
    obj = bpy.data.objects.new('POSED_DIAGNOSTIC_' + variant, data)
    scene.collection.objects.link(obj)
    obj.data.materials.append(production)
    bpy.context.view_layer.update()
    native = np.empty((len(data.vertices), 3), np.float32)
    data.vertices.foreach_get('co', native.ravel())
    native = native[:, [0, 2, 1]] * np.array([1, 1, -1], np.float32)
    loop_rows = np.empty(len(data.loops), np.int32)
    data.loops.foreach_get('vertex_index', loop_rows)
    native_faces = loop_rows.reshape(-1, 3)
    native_n = np.empty((len(data.loops), 3), np.float32)
    data.corner_normals.foreach_get('vector', native_n.ravel())
    native_n = native_n[:, [0, 2, 1]] * np.array([1, 1, -1], np.float32)
    native_uv = np.empty((len(data.loops), 2), np.float32)
    # Adding custom normal attributes can invalidate a prior RNA layer handle.
    layer = data.uv_layers['TEXCOORD_0']
    assert len(layer.data) == len(data.loops)
    layer.data.foreach_get('uv', native_uv.ravel())
    native_uv[:, 1] = 1 - native_uv[:, 1]
    assert np.array_equal(native, p.astype(np.float32))
    assert np.array_equal(native_faces, faces)
    assert all(np.all(np.isfinite(x)) for x in (native, native_n, native_uv))
    reference_n = n[faces.ravel()]
    normalized_native_n = native_n.astype(float) / np.linalg.norm(native_n.astype(float), axis=1, keepdims=True)
    angle = np.degrees(np.arccos(np.clip(np.einsum('ij,ij->i', normalized_native_n, reference_n), -1, 1)))
    geometry_path = out / (variant + '-native-geometry.npz')
    np.savez_compressed(geometry_path, positions=native, corner_normals=native_n,
                        corner_uvs=native_uv, faces=native_faces)
    manifest['cases'].append({'variant': variant, 'pose_arrays_sha256': payload_hash,
        'rows': len(p), 'faces': len(faces), 'cap_faces': int(capmask.sum()),
        'native_positions_exact_float32_conversion': True,
        'native_position_max_component_quantization_m': float(np.max(np.abs(native.astype(float) - p))),
        'native_face_rows_exact': True,
        'native_corner_normal_angle_degrees_quantiles': np.quantile(angle, [0, .5, .9, .99, 1]).tolist(),
        'native_uv_roundtrip_max_component_error': float(np.max(np.abs(native_uv.astype(float) - uv[faces.ravel()].astype(float)))),
        'native_geometry_file': geometry_path.name,
        'native_geometry_sha256': hashlib.sha256(geometry_path.read_bytes()).hexdigest()})
    for mode in requests['diagnostic_modes']:
        obj.data.materials[0] = production if mode == 'production_pbr' else neutral
        assert mode in ('production_pbr', 'neutral')
        for request in requests['views']:
            x, y, z = request['target_gltf']
            target = Vector((x, -z, y))
            az = math.radians(request['angle']); el = math.radians(request['elevation'])
            direction = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
            cam.location = target + direction * ns['height'] * 4
            cam.rotation_euler = (target - cam.location).to_track_quat('-Z', 'Y').to_euler()
            camdata.ortho_scale = request['span']
            scene.render.resolution_x, scene.render.resolution_y = request['resolution']
            name = variant + '_' + mode + '_' + request['name']
            path = out / (name + '.png')
            scene.render.filepath = str(path)
            bpy.ops.render.render(write_still=True)
            manifest['views'].append({'file': path.name, 'variant': variant, 'mode': mode,
                                      'same_camera_request': request,
                                      'pose_arrays_sha256': payload_hash,
                                      'sha256': hashlib.sha256(path.read_bytes()).hexdigest()})
            save_manifest()
            print(json.dumps({'rendered': name}), flush=True)
    assert hashlib.sha256(payload_path.read_bytes()).hexdigest() == payload_hash
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.meshes.remove(data)
assert hashlib.sha256(source.read_bytes()).hexdigest() == manifest['source_material_glb_sha256']
manifest['source_and_pose_inputs_unchanged'] = True
manifest['complete'] = True
save_manifest()

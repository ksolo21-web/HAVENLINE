"""Blender-only paired causal control: disconnect character NormalMap inputs in memory.

No GLB, material asset, geometry, source, skin or animation is exported/modified.
The production material stays untouched. Only diagnostic PNGs/pose observations
are saved, with the same frozen lighting/camera/render setup as the parent views.
"""
import ast
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
renderer = ROOT / 'local_rig/render_native_requests.py'
expected = '83280f8363c5cc3f69d4c49b07679bfd04dc21705ab83f4a361192556d3605bb'
assert hashlib.sha256(renderer.read_bytes()).hexdigest() == expected
tree = ast.parse(renderer.read_text())
body = []
for node in tree.body:
    if isinstance(node, ast.For) and isinstance(node.target, ast.Name) and node.target.id == 'row':
        break
    body.append(node)
else:
    raise RuntimeError('Frozen renderer capture loop not found')
namespace = {'__file__': str(renderer), '__name__': 'frozen_native_setup'}
exec(compile(ast.Module(body=body, type_ignores=[]), str(renderer), 'exec'), namespace)
bpy = namespace['bpy']
mesh = namespace['mesh']
manifest = namespace['manifest']
changed = []
for material in mesh.data.materials:
    if material is None or not material.use_nodes:
        continue
    for node in material.node_tree.nodes:
        if node.type != 'BSDF_PRINCIPLED':
            continue
        socket = node.inputs['Normal']
        for link in list(socket.links):
            assert link.from_node.type == 'NORMAL_MAP', 'Unexpected normal input; causal scope is not supported'
            changed.append({'material': material.name, 'node': node.name,
                            'input': socket.name, 'from_node': link.from_node.name,
                            'from_type': link.from_node.type,
                            'strength': float(link.from_node.inputs['Strength'].default_value)})
            material.node_tree.links.remove(link)
assert changed, 'No normal-map links were present to disable'
manifest['status'] = 'DIAGNOSTIC_NORMALMAP_DISABLED_IN_MEMORY_NOT_DELIVERABLE'
manifest['diagnostic_material_changes'] = changed
manifest['production_materials_modified_on_disk'] = False
manifest['diagnostic_script_sha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
manifest['same_frozen_scene_setup_script_sha256'] = expected
manifest['scope'] = 'Causal normal-map control only; disabling production materials is not an approved fix.'
for row in namespace['requests']['views']:
    namespace['capture'](row['name'], row['clip'], row['seconds'], row['angle'],
        row['target_gltf'], row['span'], row['elevation'], row['resolution'], row['floor_visible'])
source = namespace['source']
assert hashlib.sha256(source.read_bytes()).hexdigest() == namespace['sha']
manifest['source_unchanged'] = True
manifest['completed_diagnostic_views'] = len(manifest['views'])
(namespace['out'] / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')

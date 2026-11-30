"""Blender diagnostic-only neutral and unlit controls using the frozen native scene.

All substitutions occur in memory. No production material, image, GLB or blend
file is saved. Use the same actual GLB pose/cameras for a causal comparison.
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
    if isinstance(node,ast.For) and isinstance(node.target,ast.Name) and node.target.id=='row':
        break
    body.append(node)
else:
    raise RuntimeError('Pinned renderer capture loop not found')
ns = {'__file__':str(renderer),'__name__':'frozen_native_scene'}
exec(compile(ast.Module(body=body,type_ignores=[]),str(renderer),'exec'),ns)
bpy, mesh = ns['bpy'],ns['mesh']
assert len(mesh.data.materials) == 1
original = mesh.data.materials[0]
principled = [n for n in original.node_tree.nodes if n.type=='BSDF_PRINCIPLED']
assert len(principled) == 1
links = list(principled[0].inputs['Base Color'].links)
assert len(links) == 1 and links[0].from_node.type=='TEX_IMAGE'
original_color_image = links[0].from_node.image
assert original_color_image is not None
manifest = ns['manifest']
manifest['status'] = 'DIAGNOSTIC_MATERIAL_CONTROLS_NOT_DELIVERABLE'
manifest['production_materials_modified_on_disk'] = False
manifest['diagnostic_script_sha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
manifest['same_frozen_scene_setup_script_sha256'] = expected
manifest['material_controls'] = []
for mode in ns['requests']['diagnostic_modes']:
    if mode == 'neutral':
        material = bpy.data.materials.new('Diagnostic_Neutral_Only')
        material.use_nodes = True
        shader = next(n for n in material.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
        shader.inputs['Base Color'].default_value = (.18,.18,.18,1)
        shader.inputs['Roughness'].default_value = .8
        shader.inputs['Metallic'].default_value = 0
        shader.inputs['Specular IOR Level'].default_value = 0
        assert not any(n.type=='TEX_IMAGE' for n in material.node_tree.nodes)
        assert not shader.inputs['Normal'].is_linked
        description = {'mode':mode,'shader':'Principled BSDF','base_color_scene_linear':[.18,.18,.18,1],
            'roughness':.8,'metallic':0,'specular_ior_level':0,'image_inputs':False,'normal_input':False}
    elif mode == 'unlit_basecolor':
        material = original.copy(); material.name = 'Diagnostic_Unlit_Original_Basecolor'
        shader = next(n for n in material.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
        original_color_socket = list(shader.inputs['Base Color'].links)[0].from_socket
        output = next(n for n in material.node_tree.nodes if n.type=='OUTPUT_MATERIAL' and n.is_active_output)
        for link in list(output.inputs['Surface'].links):
            material.node_tree.links.remove(link)
        emission = material.node_tree.nodes.new('ShaderNodeEmission')
        emission.inputs['Strength'].default_value = 1
        material.node_tree.links.new(original_color_socket,emission.inputs['Color'])
        material.node_tree.links.new(emission.outputs['Emission'],output.inputs['Surface'])
        assert original_color_socket.node.image == original_color_image
        description = {'mode':mode,'shader':'Emission','strength':1,
            'color_source':'Exact original material Base Color socket/texture and its UV chain',
            'image_name':original_color_image.name,'image_colorspace':original_color_image.colorspace_settings.name,
            'directional_or_pbr_lighting_affects_surface':False}
    else:
        raise ValueError('Unknown material control')
    mesh.data.materials[0] = material
    manifest['material_controls'].append(description)
    for row in ns['requests']['views']:
        ns['capture'](mode+'_'+row['name'],row['clip'],row['seconds'],row['angle'],
            row['target_gltf'],row['span'],row['elevation'],row['resolution'],row['floor_visible'])
        manifest['views'][-1]['diagnostic_mode'] = mode
mesh.data.materials[0] = original
assert hashlib.sha256(ns['source'].read_bytes()).hexdigest() == ns['sha']
manifest['source_unchanged'] = True
manifest['completed_diagnostic_views'] = len(manifest['views'])
manifest['scope'] = 'Causal material controls only. Neutral or unlit materials are not proposed production fixes.'
(ns['out']/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')

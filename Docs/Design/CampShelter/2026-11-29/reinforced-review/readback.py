"""Verify the actual GLB structure and produce exact technical readback."""
from pathlib import Path
import hashlib, json, struct, sys
folder=Path(sys.argv[1])
model=folder/'Havenline-T11-Reinforced-Shelter-Review.glb'
data=model.read_bytes()
magic,ver,total=struct.unpack_from('<4sII',data,0); assert magic==b'glTF' and ver==2 and total==len(data)
n,typ=struct.unpack_from('<I4s',data,12);assert typ==b'JSON'
g=json.loads(data[20:20+n])
binary_n,typ=struct.unpack_from('<I4s',data,20+n);assert typ==b'BIN\0'
assert 28+n+binary_n==total
images=[]
for im in g['images']:
    assert 'uri' not in im
    v=g['bufferViews'][im['bufferView']]
    assert 0<=v['byteOffset']<=binary_n-v['byteLength']
    images.append({'name':im.get('name'),'mime':im['mimeType'],'embedded_bytes':v['byteLength']})
primitives=[pr for m in g['meshes'] for pr in m['primitives']]
assert all(pr.get('mode',4)==4 and 'TEXCOORD_0' in pr['attributes'] and 'NORMAL' in pr['attributes'] and g['accessors'][pr['indices']]['count']%3==0 for pr in primitives)
record=dict(sha256=hashlib.sha256(data).hexdigest(),byte_size=len(data),mesh_count=len(g['meshes']),node_count=len(g['nodes']),primitive_count=len(primitives),
triangles=sum(g['accessors'][p['indices']]['count']//3 for p in primitives),pbr_materials=[dict(name=m.get('name'),embedded_base_color='baseColorTexture' in m.get('pbrMetallicRoughness',{}),embedded_emissive='emissiveTexture' in m,emissive_strength=m.get('extensions',{}).get('KHR_materials_emissive_strength',{}).get('emissiveStrength',1),normal_texture='normalTexture' in m,packed_metal_rough='metallicRoughnessTexture' in m.get('pbrMetallicRoughness',{}),rough_factor=m.get('pbrMetallicRoughness',{}).get('roughnessFactor',1),metal_factor=m.get('pbrMetallicRoughness',{}).get('metallicFactor',1)) for m in g['materials']],images=images)
assert all(m['embedded_base_color'] for m in record['pbr_materials'])
assert any(m['packed_metal_rough'] for m in record['pbr_materials'])
(folder/'glb-readback.json').write_text(json.dumps(record,indent=2)+'\n')
print({k:v for k,v in record.items() if k not in ('images','pbr_materials')})

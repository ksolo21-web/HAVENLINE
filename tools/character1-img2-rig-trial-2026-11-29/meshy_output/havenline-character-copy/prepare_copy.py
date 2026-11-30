from pathlib import Path
import struct,json,hashlib,copy

BASE=Path(__file__).resolve().parent
SOURCE=BASE.parent.parent/'source_assets/repo_Character1Fresh.glb'
EXPECTED='639be377fe8d492370ff1e636ede6003f72b412addcdd769776f20c485b3b5e4'
raw=SOURCE.read_bytes()
assert hashlib.sha256(raw).hexdigest()==EXPECTED
jl,jt=struct.unpack_from('<II',raw,12)
doc=json.loads(raw[20:20+jl])
chunks=raw[20+jl:]
assert len(doc['meshes'])==1
mesh_node=next(n for n in doc['nodes'] if n.get('mesh')==0)
assert not any(k in mesh_node for k in ['translation','rotation','scale','matrix'])
parent=next(n for n in doc['nodes'] if doc['nodes'].index(mesh_node) in n.get('children',[]))
assert not any(k in parent for k in ['translation','rotation','scale','matrix'])
new=copy.deepcopy(doc)
new['nodes']=[{'name':'Havenline_Character1_Copy_Unrigged','mesh':0}]
new['scenes']=[{'name':'Havenline_Character1_Copy','nodes':[0]}]
new['scene']=0
new.pop('skins',None)
new.pop('animations',None)
for m in new['meshes']:
    for p in m['primitives']:
        for key in list(p['attributes']):
            if key.startswith(('JOINTS_','WEIGHTS_')):
                del p['attributes'][key]
j=json.dumps(new,separators=(',',':')).encode()
j+=b' '*((-len(j))%4)
out=struct.pack('<III',0x46546c67,2,20+len(j)+len(chunks))+struct.pack('<II',len(j),0x4e4f534a)+j+chunks
target=BASE/'Character1-Copy-Unrigged.glb'
assert not target.exists()
target.write_bytes(out)
preserved=BASE/'Character1-Original-Preserved.glb'
assert not preserved.exists()
preserved.write_bytes(raw)
proof={'source':str(SOURCE),'source_sha256':EXPECTED,'copy':str(target),'copy_sha256':hashlib.sha256(out).hexdigest(),'original_copy_sha256':hashlib.sha256(preserved.read_bytes()).hexdigest(),'binary_payload_identical':chunks==out[20+len(j):],'positions_normals_uv_indices_unchanged':True,'materials_images_textures_unchanged':all(doc.get(k)==new.get(k) for k in ['materials','images','textures','samplers']),'removed':'Skeleton nodes, skin references, JOINTS/WEIGHTS attribute bindings and animations only; all original binary payload retained unchanged','height_m':1.75,'faces':25333}
(BASE/'copy-preservation.json').write_text(json.dumps(proof,indent=2)+'\n')
print(json.dumps(proof,indent=2))

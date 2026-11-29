"""Conservative, exact-export bounding check on added kit triangles only."""
import struct, json, hashlib, sys
from pathlib import Path
import numpy as np
path=Path(sys.argv[1])
d=path.read_bytes(); n=struct.unpack_from('<I',d,12)[0]
g=json.loads(d[20:20+n]); data=28+n
kits=[o for o in g['nodes'] if o.get('mesh') is not None and 'Reinforcement kit' in o.get('name','')]
assert len(kits)==1
node=kits[0]
def packed(i,n):
 a=g['accessors'][i]; b=g['bufferViews'][a['bufferView']]
 t={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']]
 assert not b.get('byteStride')
 return np.frombuffer(d,t,a['count']*n,data+b['byteOffset']+a.get('byteOffset',0)).reshape((-1,n))
def apply(p):
 pp=np.column_stack((p,np.ones(len(p))))
 if 'matrix' in node:
  p=(pp@np.asarray(node['matrix']).reshape((4,4)))[:,:3]
 else:
  # Blender export should decompose the converted selected attachment mesh
  # into translation only; explicitly reject unsupported rotation or scale.
  assert node.get('rotation',[0,0,0,1])==[0,0,0,1]
  assert node.get('scale',[1,1,1])==[1,1,1]
  p=p+np.asarray(node.get('translation',[0,0,0]))
 p=p[:,[0,2,1]]; p[:,1]*=-1
 return p
# Clear standing volume in front of the existing closed door. Excludes door
# leaf and threshold stone. Units are the model, not calibrated actor units.
mn=np.array([-.30,-1.04,-.702]); mx=np.array([+.30,-.700,.031])
results=[]
for pr in g['meshes'][node['mesh']]['primitives']:
 tri=apply(packed(pr['attributes']['POSITION'],3))[packed(pr['indices'],1).reshape(-1,3)]
 lo=tri.min(axis=1);hi=tri.max(axis=1)
 collisions=np.all((lo<mx)&(hi>mn),axis=1)
 results.append({'material':g['materials'][pr['material']]['name'],'tested':len(tri),'overlap':int(collisions.sum())})
out={'sha256':hashlib.sha256(d).hexdigest(),'scope':'conservative model-axis AABB for added reinforcement only; no portal, character movement, or native collision proof','entry_region_min':mn.tolist(),'entry_region_max':mx.tolist(),'primitives':results,'passed':not any(row['overlap'] for row in results)}
path.with_name('doorway-clearance-readback.json').write_text(json.dumps(out,indent=2)+'\n')
print('entry-region added overlap candidates',sum(row['overlap'] for row in results),'triangles',sum(row['tested'] for row in results))
sys.exit(0 if out['passed'] else 1)

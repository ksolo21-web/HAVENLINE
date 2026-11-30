"""Make a thin-grip COPY of the harvest axe (axe.glb, sha256 79a3c9e4...). Only the four handle parts (shaft, butt sleeve,
blue lower wrap, orange upper band) are scaled radially about the handle axis (x=z=0); every y value, the head, the blade,
the edge strip, vertex colours, normals, indices and node/material are unchanged. Uniform radial (x,z) scale of a prism keeps
its side normals, so NORMAL bytes are copied as-is.
usage: thin_axe.py <in.glb> <out.glb> <report.json>"""
import sys, json, hashlib, numpy as np, pygltflib, scipy.sparse as sp, scipy.sparse.csgraph as cg
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts'); from mobile_common import acc
src,dst,rep_path=sys.argv[1:4]
g=pygltflib.GLTF2().load(src); blob=bytearray(g.binary_blob())
p=g.meshes[0].primitives[0]; a=g.accessors[p.attributes.POSITION]; v=acc(g,bytes(blob),p.attributes.POSITION).astype(np.float32).copy()
F=acc(g,bytes(blob),p.indices).reshape(-1,3); n=len(v)
A=sp.coo_matrix((np.ones(F.size),(F.ravel(),F[:,[1,2,0]].ravel())),shape=(n,n)); _,lab=cg.connected_components(A,directed=False)
# target outer radii (corner radius = half the max diameter), metres at authored scale 1.0
TARGET={'shaft':0.0160,'butt_sleeve':0.0175,'lower_wrap_blue':0.0190,'upper_band_orange':0.0180}
def name(q):
    y0,y1=q[:,1].min(),q[:,1].max(); r=np.hypot(q[:,0],q[:,2]).max()
    if abs(q[:,0].mean())>0.01 or abs(q[:,2].mean())>0.01: return None
    if y0<-0.42 and y1>0.2: return 'shaft'
    if y0<-0.43 and abs(y1+0.26)<0.01: return 'butt_sleeve'
    if abs(y0+0.31)<0.01 and abs(y1+0.21)<0.01: return 'lower_wrap_blue'
    if abs(y0+0.15)<0.01 and abs(y1+0.05)<0.01: return 'upper_band_orange'
    return None
rep={'source':src,'source_sha256':hashlib.sha256(open(src,'rb').read()).hexdigest(),'parts':{}}
for c in np.unique(lab):
    idx=np.where(lab==c)[0]; nm=name(v[idx])
    if nm is None: continue
    r0=float(np.hypot(v[idx,0],v[idx,2]).max()); k=TARGET[nm]/r0
    rf=float(np.abs(v[idx][np.abs(v[idx,2])<1e-4,0]).max()) if (np.abs(v[idx,2])<1e-4).any() else None
    v[idx,0]*=k; v[idx,2]*=k
    rep['parts'][nm]={'vertices':int(len(idx)),'y_range':[float(v[idx,1].min()),float(v[idx,1].max())],'diameter_before_mm':round(2*r0*1000,1),
        'diameter_after_mm':round(2*TARGET[nm]*1000,1),'xz_scale':round(k,5)}
assert len(rep['parts'])==4, rep['parts'].keys()
bv=g.bufferViews[a.bufferView]; off=(bv.byteOffset or 0)+(a.byteOffset or 0)
assert (bv.byteStride or 12)==12
blob[off:off+v.nbytes]=v.tobytes(); a.min=v.min(0).tolist(); a.max=v.max(0).tolist()
g.set_binary_blob(bytes(blob)); g.meshes[0].name=g.meshes[0].name; g.nodes[0].name='t09_harvest_axe'
g.asset.extras={'variant':'thin_grip_32_38mm','derived_from':'axe.glb '+rep['source_sha256']}
g.save_binary(dst)
raw=open(dst,'rb').read(); rep.update({'output':dst,'output_sha256':hashlib.sha256(raw).hexdigest(),'output_bytes':len(raw),
  'triangles':int(len(F)),'vertices':int(n),'bbox_min':a.min,'bbox_max':a.max,'overall_length_m':round(a.max[1]-a.min[1],4),
  'unchanged':'all y values, head/blade/edge/eye parts, colours, normals, indices, material, node'})
json.dump(rep,open(rep_path,'w'),indent=1); print(json.dumps(rep,indent=1))

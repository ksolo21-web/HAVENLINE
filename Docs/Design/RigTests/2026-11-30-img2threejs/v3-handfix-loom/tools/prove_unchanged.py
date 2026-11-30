"""Proof that everything outside the hands is byte-identical between Alfred's v2 input and the hand-fix output.
For rigged/walking/running: (1) every bufferView not owned by prim0's 6 accessors is byte-identical (IBMs, animations,
the 3 original texture images, ...); (2) glTF JSON for nodes/skins/animations/samplers/original images/textures/
materials/other accessors is identical; (3) prim0 per-vertex bytes (POSITION, NORMAL, TEXCOORD_0, JOINTS_0, WEIGHTS_0)
are compared through the compaction map; changed + removed vertices must all be hand vertices; (4) every original
triangle that touches no changed/removed vertex is still present; (5) original images match the untouched Meshy source."""
import sys, json, hashlib, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from pygltflib import GLTF2
from hflib import load, hand_mask
W='/workspace/c1-rig-test/handfix-loom/work/'; SRC='/workspace/c1-rig-test/meshy2/'
ORIG='/home/box/Downloads/Meshy_AI_Arctic_Aviator_20260817_texture.glb'
keep=np.load(W+'compact_keep.npy'); remap=np.full(len(keep),-1); remap[keep]=np.arange(keep.sum())
CT={5126:np.float32,5121:np.uint8,5123:np.uint16,5125:np.uint32}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def view(g,blob,i): bv=g.bufferViews[i]; o=bv.byteOffset or 0; return blob[o:o+bv.byteLength]
def acc(g,blob,i):
    a=g.accessors[i]; b=view(g,blob,a.bufferView); return np.frombuffer(b,CT[a.componentType],count=a.count*NC[a.type],offset=a.byteOffset or 0).reshape(a.count,NC[a.type])
def sha(b): return hashlib.sha256(b).hexdigest()
out={}
mh=load(SRC+'rigged_reweighted.glb'); hand=hand_mask(mh,'Left',2)|hand_mask(mh,'Right',2); hand0=hand_mask(mh,'Left',0)|hand_mask(mh,'Right',0)
og=GLTF2().load(ORIG); ob=og.binary_blob(); orig_imgs=[sha(view(og,ob,im.bufferView)) for im in og.images]
for name in ['rigged','walking','running']:
    a=GLTF2().load(SRC+name+'_reweighted.glb'); ab=a.binary_blob(); b=GLTF2().load(W+f'after_{name}.glb'); bb=b.binary_blob()
    pa=a.meshes[0].primitives[0]; pb=b.meshes[0].primitives[0]
    p0acc=[pa.attributes.POSITION,pa.attributes.NORMAL,pa.attributes.TEXCOORD_0,pa.attributes.JOINTS_0,pa.attributes.WEIGHTS_0,pa.indices]
    p0views={a.accessors[i].bufferView for i in p0acc}
    r={}
    same=[i for i in range(len(a.bufferViews)) if i not in p0views and view(a,ab,i)==view(b,bb,i)]
    diff=[i for i in range(len(a.bufferViews)) if i not in p0views and view(a,ab,i)!=view(b,bb,i)]
    r['bufferviews_outside_prim0_identical']=f'{len(same)}/{len(a.bufferViews)-len(p0views)}'; r['bufferviews_outside_prim0_differing']=diff
    J=lambda g,k: json.dumps([x.to_dict() if hasattr(x,'to_dict') else x for x in getattr(g,k)],sort_keys=True,default=str)
    for k in ['nodes','skins','animations','samplers','scenes']: r[f'json_{k}_identical']=J(a,k)==J(b,k)
    r['json_original_images_identical']=json.dumps([i.to_dict() for i in a.images],sort_keys=True)==json.dumps([i.to_dict() for i in b.images[:len(a.images)]],sort_keys=True)
    r['json_original_textures_identical']=json.dumps([i.to_dict() for i in a.textures],sort_keys=True)==json.dumps([i.to_dict() for i in b.textures[:len(a.textures)]],sort_keys=True)
    r['json_original_material_identical']=json.dumps([i.to_dict() for i in a.materials],sort_keys=True)==json.dumps([i.to_dict() for i in b.materials[:len(a.materials)]],sort_keys=True)
    r['json_other_accessors_identical']=all(json.dumps(a.accessors[i].to_dict(),sort_keys=True)==json.dumps(b.accessors[i].to_dict(),sort_keys=True) for i in range(len(a.accessors)) if i not in p0acc)
    r['prim0_material_unchanged']=pa.material==pb.material
    imgs=[sha(view(a,ab,im.bufferView)) for im in a.images]; imgs_b=[sha(view(b,bb,im.bufferView)) for im in b.images[:len(a.images)]]
    r['original_images_sha256']=imgs; r['original_images_identical_in_output']=imgs==imgs_b
    r['original_images_identical_to_meshy_source']=sorted(imgs)==sorted(orig_imgs)
    changed=np.zeros(len(keep),bool)
    for nm_,ia,ib in [('POSITION',pa.attributes.POSITION,pb.attributes.POSITION),('NORMAL',pa.attributes.NORMAL,pb.attributes.NORMAL),('TEXCOORD_0',pa.attributes.TEXCOORD_0,pb.attributes.TEXCOORD_0),('JOINTS_0',pa.attributes.JOINTS_0,pb.attributes.JOINTS_0),('WEIGHTS_0',pa.attributes.WEIGHTS_0,pb.attributes.WEIGHTS_0)]:
        A_=acc(a,ab,ia)[keep]; B_=acc(b,bb,ib); d=(A_.view(np.uint8).reshape(len(A_),-1)!=B_.view(np.uint8).reshape(len(B_),-1)).any(1)
        changed[np.where(keep)[0][d]]=True; r[f'changed_{nm_}']=int(d.sum())
    removed=~keep; touched=changed|removed
    r['vertices_total_before']=int(len(keep)); r['vertices_removed_old_caps']=int(removed.sum()); r['vertices_changed']=int(changed.sum())
    r['vertices_untouched_byte_identical']=int((~touched).sum())
    r['touched_outside_hand_mask_grow2']=int((touched&~hand).sum()); r['touched_outside_hand_dominant_bone_mask']=int((touched&~hand0).sum())
    Fa=acc(a,ab,pa.indices).reshape(-1,3).astype(np.int64); Fb=acc(b,bb,pb.indices).reshape(-1,3).astype(np.int64)
    untouchedF=~touched[Fa].any(1); setB=set(map(tuple,Fb.tolist()))
    present=np.array([tuple(remap[f]) in setB for f in Fa[untouchedF].tolist()])
    r['faces_untouched']=int(untouchedF.sum()); r['faces_untouched_present_identical']=int(present.sum())
    r['triangles_before']=int(len(Fa)); r['triangles_after_prim0']=int(len(Fb))
    pw=b.meshes[0].primitives[1]; r['triangles_after_walls_prim1']=int(b.accessors[pw.indices].count//3); r['vertices_after']=int(b.accessors[pb.attributes.POSITION].count+b.accessors[pw.attributes.POSITION].count)
    r['bones']=len(b.skins[0].joints); r['images_after']=[(im.name,im.mimeType) for im in b.images]
    r['PASS']=bool(len(diff)==0 and r['json_nodes_identical'] and r['json_skins_identical'] and r['json_animations_identical'] and r['original_images_identical_in_output'] and r['touched_outside_hand_mask_grow2']==0 and r['faces_untouched']==r['faces_untouched_present_identical'] and r['json_other_accessors_identical'])
    out[name]=r; print(name,json.dumps(r,default=str))
json.dump(out,open('/workspace/c1-rig-test/handfix-loom/final/prove_unchanged.json','w'),indent=1,default=str)

"""Crowd LOD (Loom v5): ~8.5k-tri version of the v5 hero mesh on the SAME 66-bone skeleton (proof of method for the
1.75 m survivor rigs; Coat A itself is player-only). Texture-aware quadric decimation (pymeshlab, optimal placement OFF,
so every kept vertex is an original hero vertex with its exact v5 skin weights, normal and UV) with per-region budgets.
Each output corner takes the hero split-vertex (same welded id) whose UV is nearest meshlab's wedge UV, so UV seams and
islands come from the hero mesh (no re-projection). usage: crowd_lod.py <hero arrays.npz> <out.npz> <report.json>"""
import sys, os, json, numpy as np, pymeshlab
from collections import defaultdict
A=dict(np.load(sys.argv[1])); P,N,UV,J,W,F,wel,rf=A['P'],A['N'],A['UV'],A['J'],A['W'],A['F'],A['welded'],A['region_f']
BUD={'hands':int(os.environ.get('C_HANDS','1500')),'face':int(os.environ.get('C_FACE','1100')),'belt':int(os.environ.get('C_BELT','400')),'body':int(os.environ.get('C_BODY','5500'))}
_,first=np.unique(wel,return_index=True); nw=wel.max()+1; rep_v=np.zeros(nw,int); rep_v[wel[first]]=first
Pw=P[rep_v].astype(np.float64); Fw=wel[F]
keep=(Fw[:,0]!=Fw[:,1])&(Fw[:,1]!=Fw[:,2])&(Fw[:,0]!=Fw[:,2])
def write_ply(path,V,Fi,fq,wuv):
    ids=np.arange(len(V))
    vt=np.dtype([('x','<f8'),('y','<f8'),('z','<f8'),('red','u1'),('green','u1'),('blue','u1'),('alpha','u1')])
    va=np.zeros(len(V),vt); va['x'],va['y'],va['z']=V.T; va['red']=ids&255; va['green']=(ids>>8)&255; va['blue']=(ids>>16)&255; va['alpha']=255
    ft=np.dtype([('n','u1'),('i','<i4',3),('tn','u1'),('t','<f4',6),('quality','<f4')])
    fa=np.zeros(len(Fi),ft); fa['n']=3; fa['i']=Fi; fa['tn']=6; fa['t']=wuv.reshape(-1,6); fa['quality']=fq
    hdr=("ply\nformat binary_little_endian 1.0\ncomment TextureFile atlas_base.png\n"
         f"element vertex {len(V)}\nproperty double x\nproperty double y\nproperty double z\nproperty uchar red\nproperty uchar green\nproperty uchar blue\nproperty uchar alpha\n"
         f"element face {len(Fi)}\nproperty list uchar int vertex_indices\nproperty list uchar float texcoord\nproperty float quality\nend_header\n")
    with open(path,'wb') as f: f.write(hdr.encode()); f.write(va.tobytes()); f.write(fa.tobytes())
write_ply('/tmp/c1dbg/crowd_in.ply',Pw,Fw[keep].astype(np.int32),rf[keep].astype(np.float32),UV[F[keep]].astype(np.float32))
ms=pymeshlab.MeshSet(); ms.load_new_mesh('/tmp/c1dbg/crowd_in.ply'); rep={'budgets':BUD,'in_tris':int(len(F))}
for rid,name in [(0,'body'),(2,'belt'),(1,'face'),(3,'hands')]:
    fq=ms.current_mesh().face_scalar_array()
    if (fq==rid).sum()<=BUD[name]: continue
    ms.compute_selection_by_condition_per_face(condselect=f'(fq == {rid})')
    ms.meshing_decimation_quadric_edge_collapse_with_texture(targetfacenum=BUD[name],qualitythr=0.5,extratcoordw=1.0,preserveboundary=True,boundaryweight=2.0,optimalplacement=False,preservenormal=True,planarquadric=False,selected=True)
    ms.set_selection_none()
cm=ms.current_mesh(); V=cm.vertex_matrix(); Fo=cm.face_matrix(); WT=cm.wedge_tex_coord_matrix().reshape(-1,3,2); fq=cm.face_scalar_array()
pk=defaultdict(list)
for i,pp in enumerate(map(bytes,np.ascontiguousarray(Pw).view(np.uint8).reshape(nw,-1))): pk[pp].append(i)
cand=[pk[bytes(pp)] for pp in np.ascontiguousarray(V,dtype=np.float64).view(np.uint8).reshape(len(V),-1)]
assert all(len(c)>0 for c in cand)
domb=J[np.arange(len(P)),np.argmax(W,1)]
ids=np.array([c[0] for c in cand]); amb=np.array([len(c)>1 for c in cand])
nbr=defaultdict(set)
for f in Fo:
    for k in range(3): nbr[f[k]].update(f)
for v in np.where(amb)[0]:
    fs=[domb[rep_v[ids[u]]] for u in nbr[v] if u!=v and not amb[u]]
    if fs:
        maj=max(set(fs),key=fs.count); best=[c for c in cand[v] if domb[rep_v[c]]==maj]
        if best: ids[v]=best[0]
splits=defaultdict(list)
for v,w in enumerate(wel): splits[w].append(v)
corner=np.zeros((len(Fo),3),int)
for fi,f in enumerate(Fo):
    for k in range(3):
        c=splits[ids[f[k]]]; corner[fi,k]=c[int(np.argmin(np.abs(UV[c]-WT[fi,k]).sum(1)))] if len(c)>1 else c[0]
used,inv=np.unique(corner.ravel(),return_inverse=True); Fn=inv.reshape(-1,3)
out=dict(P=P[used],N=N[used],UV=UV[used],J=J[used],W=W[used],F=Fn.astype(np.int64),src=A['src'][used],welded=wel[used],region_f=fq.astype(np.int8))
t=UV[used][Fn]*1024; ar=0.5*np.abs((t[:,1,0]-t[:,0,0])*(t[:,2,1]-t[:,0,1])-(t[:,2,0]-t[:,0,0])*(t[:,1,1]-t[:,0,1]))
rep.update({'out_tris':int(len(Fn)),'out_verts':int(len(used)),'region_tris':{n:int((fq==i).sum()) for i,n in enumerate(['body','face','belt','hands'])},
            'ambiguous_resolved':int(amb.sum()),'uv_area_lt_0.01px2_at_1024':int((ar<0.01).sum())})
np.savez(sys.argv[2],**out); json.dump(rep,open(sys.argv[3],'w'),indent=1); print(rep)

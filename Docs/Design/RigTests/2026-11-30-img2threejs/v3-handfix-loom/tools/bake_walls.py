"""Bake the side-wall texture set (base colour, metallic-roughness, normal) from neighbouring glove texels.
Each wall gets a rectangle in a small atlas; texel (s,t) samples the original glove surface of the SAME finger,
mirrored from the dorsal crease (t<0.5) and the palmar crease (t>0.5), cross-faded over t 0.35-0.65.
The original textures are only read."""
import sys, io, json, pickle, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
from PIL import Image
def sstep(e0,e1,x): t=np.clip((x-e0)/(e1-e0),0,1); return t*t*(3-2*t)
W_DIR='/workspace/c1-rig-test/handfix-loom/work/'
m=load('/workspace/c1-rig-test/meshy2/rigged_reweighted.glb'); g=m.g
UV0=m.acc(g.meshes[0].primitives[0].attributes.TEXCOORD_0); P0=m.P; F0=m.F
walls=pickle.load(open(W_DIR+'walls.pkl','rb')); A=np.load(W_DIR+'after_arrays.npz')
VP=A['VP']; capF=A['capF']
def img(i):
    bv=g.bufferViews[g.images[i].bufferView]; return np.asarray(Image.open(io.BytesIO(m.blob[bv.byteOffset:bv.byteOffset+bv.byteLength])).convert('RGB'))
tex={'base':img(g.textures[g.materials[0].pbrMetallicRoughness.baseColorTexture.index].source),
     'mr':img(g.textures[g.materials[0].pbrMetallicRoughness.metallicRoughnessTexture.index].source),
     'nrm':img(g.textures[g.materials[0].normalTexture.index].source)}
print({k:v.shape for k,v in tex.items()})
def sample(T,uv):
    H,Wd=T.shape[:2]; x=uv[:,0]*Wd-0.5; y=uv[:,1]*H-0.5
    x0=np.floor(x).astype(int); y0=np.floor(y).astype(int); fx=(x-x0)[:,None]; fy=(y-y0)[:,None]
    x0c=np.clip(x0,0,Wd-1); x1c=np.clip(x0+1,0,Wd-1); y0c=np.clip(y0,0,H-1); y1c=np.clip(y0+1,0,H-1)
    T=T.astype(np.float32)
    return (T[y0c,x0c]*(1-fx)*(1-fy)+T[y0c,x1c]*fx*(1-fy)+T[y1c,x0c]*(1-fx)*fy+T[y1c,x1c]*fx*fy)
def closest_on_tris(p,a,b,c):
    # Ericson closest point, vectorised; returns barycentric (u,v,w)
    ab=b-a; ac=c-a; ap=p-a
    d1=(ab*ap).sum(-1); d2=(ac*ap).sum(-1)
    bp=p-b; d3=(ab*bp).sum(-1); d4=(ac*bp).sum(-1)
    cp=p-c; d5=(ab*cp).sum(-1); d6=(ac*cp).sum(-1)
    va=d3*d6-d5*d4; vb=d5*d2-d1*d6; vc=d1*d4-d3*d2
    den=np.where(np.abs(va+vb+vc)>1e-20,va+vb+vc,1e-20); v=vb/den; w=vc/den; u=1-v-w
    bc=np.stack([u,v,w],-1)
    m1=(d1<=0)&(d2<=0); bc[m1]=[1,0,0]
    m2=(d3>=0)&(d4<=d3); bc[m2]=[0,1,0]
    m3=(d6>=0)&(d5<=d6); bc[m3]=[0,0,1]
    m4=(vc<=0)&(d1>=0)&(d3<=0)&~(m1|m2|m3); t=d1/np.where(d1-d3!=0,d1-d3,1); bc[m4]=np.stack([1-t,t,0*t],-1)[m4]
    m5=(vb<=0)&(d2>=0)&(d6<=0)&~(m1|m2|m3|m4); t=d2/np.where(d2-d6!=0,d2-d6,1); bc[m5]=np.stack([1-t,0*t,t],-1)[m5]
    m6=(va<=0)&((d4-d3)>=0)&((d5-d6)>=0)&~(m1|m2|m3|m4|m5); t=(d4-d3)/np.where((d4-d3)+(d5-d6)!=0,(d4-d3)+(d5-d6),1); bc[m6]=np.stack([0*t,1-t,t],-1)[m6]
    q=bc[...,0:1]*a+bc[...,1:2]*b+bc[...,2:3]*c
    return q,bc
restF=np.setdiff1d(np.arange(len(F0)),capF)
fn=np.cross(P0[F0[:,1]]-P0[F0[:,0]],P0[F0[:,2]]-P0[F0[:,0]]); fa=np.linalg.norm(fn,axis=1); fnu=fn/np.maximum(fa,1e-15)[:,None]
mbm=np.load('/workspace/c1-rig-test/meshy2/membership_v2.npz')
# texel density of the glove fingers
fing_f=restF[np.isin(F0[restF],np.where(mbm['lab']>=0)[0]).all(1)]
uva=np.abs(np.cross(np.c_[UV0[F0[fing_f,1]]-UV0[F0[fing_f,0]],np.zeros(len(fing_f))],np.c_[UV0[F0[fing_f,2]]-UV0[F0[fing_f,0]],np.zeros(len(fing_f))])[:,2])/2
dens=np.sqrt(uva.sum()*tex['base'].shape[0]**2/(fa[fing_f].sum()/2)); print('glove base texel density px/m',round(dens))
DPX=min(dens,12000.0)  # px per metre for the patch
LEATHER=(1504,5632,96,272)  # clean pebbled-glove rect in the 8192 base texture (found by find_leather.py)
DON=float(__import__('os').environ.get('DON','0.007'))  # mirror reach (m) at t=0.65
def donor_uv(Qorig_pts,lat_in,face_pool,dorsal):
    """mirror: walk inward (lat_in) from crease point by distance, snap to own-finger glove faces facing dorsal/palmar"""
    pass
rects=[]; GUT=8
for w in walls:
    Q=w['Qorig']; ids=w['ids']; ap=w['apex']
    Ls=max(np.linalg.norm(np.diff(Q[:ap+1],axis=0),axis=1).sum(),np.linalg.norm(np.diff(Q[ap:],axis=0),axis=1).sum())
    H=np.median(np.linalg.norm(Q[:ap+1][np.linspace(0,ap,8).astype(int)]-Q[ap:][::-1][np.linspace(0,len(Q)-ap-1,8).astype(int)],axis=1))
    w['rw']=int(np.clip(np.ceil(Ls*DPX),64,768)); w['rh']=int(np.clip(np.ceil(H*DPX),48,512)); w['H']=float(H); w['Ls']=float(Ls)
# shelf packing
order=sorted(range(len(walls)),key=lambda i:-walls[i]['rh'])
AT=512
while True:
    x=y=GUT; rowh=0; ok=True
    for i in order:
        w=walls[i]
        if x+w['rw']+GUT>AT: x=GUT; y+=rowh+2*GUT; rowh=0
        w['rx'],w['ry']=x,y; x+=w['rw']+2*GUT; rowh=max(rowh,w['rh'])
        if y+w['rh']+GUT>AT: ok=False
    if ok: break
    AT*=2
print('atlas',AT,[(w['rw'],w['rh']) for w in walls])
OUT={k:np.zeros((AT,AT,3),np.float32) for k in tex}; filled=np.zeros((AT,AT),bool)
VUV=np.zeros((len(VP),2))
for wi,w in enumerate(walls):
    si=SIDES.index(w['side']); L=FING.index(w['finger']); lat_in=np.array(w['lat_in'])
    own=np.where((mbm['lab']==L)&(mbm['side']==si))[0]
    # own-finger faces incl. knuckle band: faces with >=2 verts within 2.5 cm of the wall chain on own side
    near=np.where(np.linalg.norm(P0-Q.mean(0) if False else P0-w['Qorig'].mean(0),axis=1)<0.06)[0]
    lat=(P0[near]-w['Qorig'].mean(0))@lat_in
    ownside=near[lat>-0.0008]
    mask=np.zeros(len(P0),bool); mask[ownside]=True
    pool=restF[mask[F0[restF]].all(1)]
    dors=pool[fnu[pool,1]>-0.35]; palm=pool[fnu[pool,1]<0.35]
    Q=w['Qorig']; ap=w['apex']; Dq=Q[:ap+1]; Pq=Q[ap:][::-1]
    sD=w['s'][:ap+1]; sP=w['s'][ap:][::-1]
    rw,rh=w['rw'],w['rh']
    ss=(np.arange(rw)+0.5)/rw; tt=(np.arange(rh)+0.5)/rh
    S,T=np.meshgrid(ss,tt)  # rh x rw
    S=S.ravel(); T=T.ravel()
    def interp(Qs,sv,s):
        j=np.clip(np.searchsorted(sv,s,side='right')-1,0,len(sv)-2); t=np.clip((s-sv[j])/np.maximum(sv[j+1]-sv[j],1e-9),0,1)
        return Qs[j]*(1-t)[:,None]+Qs[j+1]*t[:,None]
    Dp=interp(Dq,sD,S); Pp=interp(Pq,sP,S)
    cols={}
    # LEATHER mode: wall grain = a clean pebbled-glove rectangle of the ORIGINAL base texture (same glove, same texel
    # density), colour-matched to this wall's crease texels and blended into the exact crease texels at both edges.
    X0,Y0,RW,RH=LEATHER
    flip_s=(wi%2==1); flip_t=(wi%4>=2)
    ss_=1-S if flip_s else S; tt_=1-T if flip_t else T
    px=X0+4+tt_*min(rh,RW-8); py=Y0+4+ss_*min(rw,RH-8)   # wall t -> donor u (columns), wall s -> donor v (rows)
    duv=np.stack([px/tex['base'].shape[1],py/tex['base'].shape[0]],1)
    cols={k:sample(tex[k],duv) for k in tex}
    cols['nrm']=cols['nrm'][:,[1,0,2]]  # transposed mapping: swap tangent x/y
    # crease texels along both chains (UV lerp between consecutive chain vertices unless they sit in different charts)
    def chain_tex(chain_ids,sv,s):
        uvs=UV0[chain_ids]; j=np.clip(np.searchsorted(sv,s,side='right')-1,0,len(sv)-2); t=np.clip((s-sv[j])/np.maximum(sv[j+1]-sv[j],1e-9),0,1)
        jump=np.linalg.norm(uvs[j+1]-uvs[j],axis=1)>0.01
        uv=np.where(jump[:,None],np.where((t<0.5)[:,None],uvs[j],uvs[j+1]),uvs[j]*(1-t)[:,None]+uvs[j+1]*t[:,None])
        return {k:sample(tex[k],uv) for k in tex}
    ids=np.array(w['ids']); eD=chain_tex(ids[:ap+1],sD,S); eP=chain_tex(ids[ap:][::-1],sP,S)
    # colour match the grain to the mean crease colour of this wall (per channel gain), then edge blend
    target=(eD['base'].mean(0)+eP['base'].mean(0))/2; gain=target/np.maximum(cols['base'].mean(0),1); cols['base']=cols['base']*gain
    eb_d=(1-sstep(0.0,0.2,T))[:,None]; eb_p=(1-sstep(0.0,0.2,1-T))[:,None]
    xs=w['rx']+np.tile(np.arange(rw),rh); ys=w['ry']+np.repeat(np.arange(rh),rw)
    for k in tex:
        c=cols[k]*(1-eb_d-eb_p)+eD[k]*eb_d+eP[k]*eb_p
        OUT[k][ys,xs]=c
    w['gain']=gain.round(3).tolist()
    filled[ys,xs]=True
    # vertex UVs: s along x, t along y (texel centres at the rect edges)
    for r_,(row,rs,rt) in enumerate(zip(w['rows'],w['rows_s'],w['rows_t'])):
        for vi,sv_,tv_ in zip(row,rs,rt):
            VUV[vi]=[(w['rx']+0.5+sv_*(rw-1))/AT,(w['ry']+0.5+tv_*(rh-1))/AT]
# flatten tangent-space normals slightly (frames differ from the donor charts)
n=OUT['nrm']/255*2-1; n[...,:2]*=1.0; n/=np.maximum(np.linalg.norm(n,axis=-1,keepdims=True),1e-6); OUT['nrm']=(n+1)/2*255
# gutter dilation
from scipy.ndimage import distance_transform_edt
_,(iy,ix)=distance_transform_edt(~filled,return_indices=True)
for k in OUT:
    O=OUT[k][iy,ix]; Image.fromarray(np.clip(O,0,255).astype(np.uint8)).save(W_DIR+f'wall_{k}.png')
np.save(W_DIR+'wall_uv.npy',VUV)
json.dump({'atlas':AT,'glove_density_px_per_m':float(dens),'patch_density_px_per_m':float(DPX),'leather_rect_px':LEATHER,'rects':[{k:w[k] for k in ('side','finger','rx','ry','rw','rh','H','Ls','gain')} for w in walls]},open(W_DIR+'bake_report.json','w'),indent=1)
print('done')

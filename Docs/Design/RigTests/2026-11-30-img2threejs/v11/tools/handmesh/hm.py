"""Loom hand-mesh lib: Warden wlib Rig with swappable arrays + Warden-equivalent fist metrics."""
import sys,json,numpy as np
sys.path.insert(0,'/workspace/warden-c1v4m/v6-prestage'); from wlib import *
GLBP='/workspace/c1-rig-test/handfix-loom/mobile/c1_coatA_mobile_rigged_v6.glb'
FING=['Thumb','Index','Middle','Ring','Pinky']
class HM:
    def __init__(s,arr=None,glb=GLBP):
        s.m=Rig(glb)
        if arr is not None: s.set(arr)
        else: s._derive()
    def set(s,A):
        m=s.m; m.P=np.asarray(A['P'],float); m.UV=np.asarray(A['UV'],float); m.Jt=np.asarray(A['J']).astype(int); W=np.asarray(A['W'],float); m.W=W/W.sum(1,keepdims=True); m.F=np.asarray(A['F']).astype(int)
        s._derive()
    def _derive(s):
        m=s.m; m.dom=m.Jt[np.arange(len(m.P)),m.W.argmax(1)]; m.domname=np.array(m.names)[m.dom]
        key=np.round(m.P/1e-6).astype(np.int64); _,m.weld=np.unique(key,axis=0,return_inverse=True); m.weld=m.weld.ravel()
        s.dn=m.domname.astype(str); s.E=edges(m.F); s.P0=m.skin({}); s.cache={}
    def verts(s,side,pred): return np.where([d.startswith(side+'Hand') and pred(d[len(side)+4:]) for d in s.dn])[0]
    def faces_of(s,v):
        b=np.zeros(len(s.m.P),bool); b[v]=True; return np.where(b[s.m.F].all(1))[0]
    def sets(s,side):
        if side in s.cache: return s.cache[side]
        H=s.verts(side,lambda r:True); HF=s.faces_of(H); PALM=s.verts(side,lambda r:r=='')
        FV={f:s.verts(side,lambda r,f=f:r.startswith(f)) for f in FING}; DIST={f:s.verts(side,lambda r,f=f:r in(f+'3',f+'4')) for f in FING}
        CF={f:s.faces_of(np.r_[PALM,FV['Thumb']] if f!='Thumb' else np.r_[PALM,FV['Index'],FV['Middle']]) for f in FING}
        n0,pr0=tri_intersections(s.P0,s.m.F,HF,s.m.weld)
        s.cache[side]=dict(H=H,HF=HF,PALM=PALM,FV=FV,DIST=DIST,CF=CF,k0={tuple(sorted(p)) for p in pr0.tolist()},n0=n0)
        return s.cache[side]
    def uvs(s,X,faces):
        m=s.m; T=X[m.F[faces]]; U=m.UV[m.F[faces]]; d1=T[:,1]-T[:,0]; d2=T[:,2]-T[:,0]; u1=U[:,1]-U[:,0]; u2=U[:,2]-U[:,0]
        det=u1[:,0]*u2[:,1]-u1[:,1]*u2[:,0]; ok=np.abs(det)>1e-12
        Ju=(d1*u2[:,1:2]-d2*u1[:,1:2])/np.where(ok,det,1)[:,None]; Jv=(d2*u1[:,0:1]-d1*u2[:,0:1])/np.where(ok,det,1)[:,None]
        a=(Ju*Ju).sum(1); b=(Ju*Jv).sum(1); c=(Jv*Jv).sum(1); sm=np.sqrt(0.5*(a+c+np.sqrt((a-c)**2+4*b*b))); sm[~ok]=np.nan; return sm
    def fist(s,pose,side,full=True):
        S=s.sets(side); m=s.m; X=m.skin(pose)
        n,pr=tri_intersections(X,m.F,S['HF'],m.weld); k1={tuple(sorted(p)) for p in pr.tolist()}; new=sorted(k1-S['k0'])
        r=s.uvs(s.P0,S['HF']); p=s.uvs(X,S['HF'])
        out={'new':len(new),'new_list':new,'uv_rest':float(np.nanpercentile(r,99)),'uv_pose':float(np.nanpercentile(p,99)),'gaps':{}}
        if full:
            for f in FING:
                g=signed_dist(X[S['DIST'][f]],X,m.F,S['CF'][f],radius=0.05); out['gaps'][f]=float(np.nanmin(np.abs(g))*1000) if np.isfinite(g).any() else 999.
        out['X']=X; return out
def fpose(side,ang,thumb=None):
    p={}
    for f,(a,b,c) in ang.items(): p[f'{side}Hand{f}1']=[['x',a]]; p[f'{side}Hand{f}2']=[['x',b]]; p[f'{side}Hand{f}3']=[['x',c]]
    if thumb:
        for k,v in thumb.items(): p[f'{side}Hand{k}']=v
    return p

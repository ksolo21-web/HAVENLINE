"""Crowd LOD check. usage: crowd_check.py HERO_GLB CROWD_GLB OUT_JSON [--delta 60]
1) zero-UV triangles (UV area < 0.01 texel^2 at the crowd texture size) - floor 0.
2) texture transfer: for 4 sample points in every crowd triangle (area-weighted), colour from the crowd texture vs colour of the
   hero texture at the nearest hero surface point (barycentric UV of the closest hero triangle). Bad = max channel delta > delta.
   Reports bad area % overall and per dominant bone; saves a UV-space map of bad samples (crowd_bad_uv.png)."""
import sys, json, numpy as np; sys.path.insert(0,'/workspace/warden-c1v4m/v6-prestage'); from wlib import Rig, closest_on_tris
from scipy.spatial import cKDTree; from PIL import Image
h,c,out=sys.argv[1:4]; dl=float(sys.argv[sys.argv.index('--delta')+1]) if '--delta' in sys.argv else 60
H=Rig(h); C=Rig(c); H.P=H.skin({}); C.P=C.skin({});  # compare in world space at rest
TH=H.basecolor(); TC=C.basecolor(); r=TC.shape[0]
def tri_area(A): return 0.5*np.linalg.norm(np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0]),axis=1)
U=C.UV[C.F]; uva=0.5*np.abs((U[:,1,0]-U[:,0,0])*(U[:,2,1]-U[:,0,1])-(U[:,1,1]-U[:,0,1])*(U[:,2,0]-U[:,0,0]))*r*r
zero=uva<0.01; A3=tri_area(C.P[C.F])
bary=np.array([[1/3,1/3,1/3],[.6,.2,.2],[.2,.6,.2],[.2,.2,.6]])
def samp(T,uv):
    hh,ww=T.shape[:2]; x=np.clip((uv[:,0]%1)*ww,0,ww-1).astype(int); y=np.clip((uv[:,1]%1)*hh,0,hh-1).astype(int); return T[y,x]
pts=np.einsum('kb,fbd->fkd',bary,C.P[C.F]).reshape(-1,3); uvs=np.einsum('kb,fbd->fkd',bary,C.UV[C.F]).reshape(-1,2)
cc=samp(TC,uvs)
# nearest hero triangle: candidates = triangles touching the 8 nearest hero vertices
used=np.unique(H.F); kd=cKDTree(H.P[used]); _,nn=kd.query(pts,k=8); nn=used[nn]
v2f=[[] for _ in range(len(H.P))]
for fi,f in enumerate(H.F):
    for v in f: v2f[v].append(fi)
best=np.full(len(pts),np.inf); huv=np.zeros((len(pts),2))
for k in range(8):
    for slot in range(6):
        fid=np.array([v2f[v][slot] if slot<len(v2f[v]) else v2f[v][0] for v in nn[:,k]])
        T=H.P[H.F[fid]]; q=closest_on_tris(pts,T[:,0],T[:,1],T[:,2]); d=np.linalg.norm(q-pts,axis=1)
        # barycentric of q in T
        v0=T[:,1]-T[:,0]; v1=T[:,2]-T[:,0]; v2=q-T[:,0]; d00=(v0*v0).sum(1); d01=(v0*v1).sum(1); d11=(v1*v1).sum(1); d20=(v2*v0).sum(1); d21=(v2*v1).sum(1)
        den=np.maximum(d00*d11-d01*d01,1e-20); b1=(d11*d20-d01*d21)/den; b2=(d00*d21-d01*d20)/den; b0=1-b1-b2
        UVt=H.UV[H.F[fid]]; uvq=b0[:,None]*UVt[:,0]+b1[:,None]*UVt[:,1]+b2[:,None]*UVt[:,2]
        m=d<best; best[m]=d[m]; huv[m]=uvq[m]
hc=samp(TH,huv); dd=np.abs(cc-hc).max(1); bad=(dd>dl).reshape(-1,4).mean(1)
dom=C.domname[C.F[:,0]].astype(str)
by={}
for b in np.unique(dom):
    mm=dom==b; by[b]=round(float(100*(bad[mm]*A3[mm]).sum()/A3[mm].sum()),2)
worst=dict(sorted(by.items(),key=lambda x:-x[1])[:12])
NBAD=int((dd>dl).sum()); NS=len(dd); RAW=float(100*(bad*A3).sum()/A3.sum()); R={'bad_samples':NBAD,'samples':NS,'raw_pct':RAW,'crowd_tris':int(len(C.F)),'hero_tris':int(len(H.F)),'crowd_tex':list(TC.shape[:2]),'zero_uv_tris':int(zero.sum()),
   'zero_uv_area_pct_3d':round(float(100*A3[zero].sum()/A3.sum()),3),'texture_transfer_bad_area_pct':round(float(100*(bad*A3).sum()/A3.sum()),3),
   'delta':dl,'nearest_surface_dist_mm_p99':round(float(np.percentile(best,99)*1000),2),'worst_bones_bad_area_pct':worst}
im=np.zeros((512,512,3),np.uint8); xy=np.clip((uvs%1)*512,0,511).astype(int); col=np.where((dd>dl)[:,None],[255,0,255],[80,80,80]); im[xy[:,1],xy[:,0]]=col
Image.fromarray(im).save(out.rsplit('/',1)[0]+'/crowd_bad_uv.png')
print(json.dumps(R,indent=1)); json.dump(R,open(out,'w'),indent=1)

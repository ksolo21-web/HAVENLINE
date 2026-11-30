"""Knee deformation check (Loom). For each side: knee joint position vs the mesh (height ratio, centring in the leg
cross-section), weight transition UpLeg->Leg along the leg axis, and deformation when the knee (mixamorig <S>Leg) flexes
0/45/90/110/130 deg about its local X: leg-section area ratio (volume loss / candy-wrap) at the joint and +/-6 cm,
max edge stretch and min edge compression on knee-region edges, and non-adjacent self-intersections in the knee region.
usage: knee_deform.py rigged.glb out.json"""
import sys,os,json,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from hflib import load,skin,edges,tri_tri_intersections
from scipy.spatial import ConvexHull
m=load(sys.argv[1]); P=m.P; H=P[:,1].max()-P[:,1].min(); y0=P[:,1].min()
E=edges(m.F); L0=np.linalg.norm(P[E[:,0]]-P[E[:,1]],axis=1)
_,pinv=np.unique(np.round(P/1e-6).astype(np.int64),axis=0,return_inverse=True); pinv=pinv.ravel()
nm=m.nm; out={'height_m':round(float(H),4)}
def flex_axis_ok(side):
    # sign check: positive local-X flex must move the foot backward (-Z, character faces +Z)
    a=skin(m,{f'{side}Leg':[['x',45]]}); b=P
    foot=np.where(np.array([nm[d] for d in m.dom])==f'{side}Foot')[0]
    return float((a[foot,2]-b[foot,2]).mean())
for s in ['Left','Right']:
    K=m.jw[f'{s}Leg']; U=m.jw[f'{s}UpLeg']; A=m.jw[f'{s}Foot']
    leg=np.array([nm[d] in (f'{s}UpLeg',f'{s}Leg') for d in m.dom])
    sl=P[leg & (np.abs(P[:,1]-K[1])<0.01)]
    w=m.W; Jt=m.Jt; iu=nm.index(f'{s}UpLeg'); il=nm.index(f'{s}Leg')
    wl=np.array([w[i][Jt[i]==il].sum() for i in range(len(P))]); wu=np.array([w[i][Jt[i]==iu].sum() for i in range(len(P))])
    band=(wl+wu)>0.5
    ys=P[band,1]; frac=wl[band]/(wl[band]+wu[band])
    def yat(f):
        o=np.argsort(ys); fr=frac[o]; yy=ys[o]
        # smooth by binning 5 mm
        bins=np.arange(yy.min(),yy.max(),0.005); idx=np.digitize(yy,bins); prof=np.array([fr[idx==k].mean() if (idx==k).any() else np.nan for k in range(1,len(bins))])
        ok=~np.isnan(prof); bc=bins[:-1][ok]+0.0025; pr=prof[ok]
        k=np.where(pr>=f)[0]; return float(bc[k.min()]) if len(k) else None   # lowest...
    r={'knee_joint_y_m':round(float(K[1]),4),'knee_height_ratio':round(float((K[1]-y0)/H),4),'expected_ratio_anthropometric':'0.28-0.29 (knee joint centre / stature)',
       'hip_y':round(float(U[1]),4),'ankle_y':round(float(A[1]),4),'thigh_len_m':round(float(np.linalg.norm(K-U)),4),'shin_len_m':round(float(np.linalg.norm(A-K)),4)}
    if len(sl):
        r['leg_section_at_knee_x_m']=[round(float(sl[:,0].min()),4),round(float(sl[:,0].max()),4)]; r['leg_section_at_knee_z_m']=[round(float(sl[:,2].min()),4),round(float(sl[:,2].max()),4)]
        r['knee_joint_offset_from_section_centre_mm']=np.round((K[[0,2]]-np.array([sl[:,0].mean(),sl[:,2].mean()]))*1000,1).tolist()
        r['knee_joint_depth_fraction_front_to_back']=round(float((sl[:,2].max()-K[2])/np.ptp(sl[:,2])),3)
    # weight transition: heights where Leg weight share = 0.1/0.5/0.9
    o=np.argsort(ys)
    def cross(f):
        yy=ys; sel=np.abs(frac-f)<0.08; return round(float(np.median(yy[sel])-K[1])*1000,1) if sel.any() else None
    r['weight_share_Leg_10_50_90_height_rel_knee_mm']=[cross(0.1),cross(0.5),cross(0.9)]
    r['flex_sign_foot_dz_mm_at_45']=round(flex_axis_ok(s)*1000,1)
    sgn=1 if flex_axis_ok(s)<0 else -1
    reg=np.where(leg & (np.abs(P[:,1]-K[1])<0.12))[0]; rm=np.zeros(len(P),bool); rm[reg]=True
    em=rm[E].all(1)&(L0>2e-4); fr=np.where(rm[m.F].all(1))[0]
    def area(X,yc,axis_pts):
        # section perpendicular to the local bone axis: project region verts within 8 mm of the plane through yc point
        return None
    def sec_area(X,c,n):
        d=(X[reg]-c)@n; pts=X[reg][np.abs(d)<0.008]
        if len(pts)<8: return None
        b1=np.cross(n,[1,0,0]); b1/=np.linalg.norm(b1); b2=np.cross(n,b1); q=np.c_[(pts-c)@b1,(pts-c)@b2]
        try: return float(ConvexHull(q).volume)
        except Exception: return None
    rest={}
    res=[]
    for deg in [0,45,90,110,130]:
        pose={f'{s}Leg':[['x',sgn*deg]]}; X=skin(m,pose)
        c=m.jw[f'{s}Leg']  # knee stays (parent unchanged)
        # bone directions after flex
        from scipy.spatial.transform import Rotation as R
        th=(U-K)/np.linalg.norm(U-K); sh_rest=(A-K)/np.linalg.norm(A-K)
        footv=np.where(np.array([nm[d] for d in m.dom])==f'{s}Foot')[0]
        ank=X[footv].mean(0); sh=(ank-K)/np.linalg.norm(ank-K)
        bis=(th-sh); bis/=np.linalg.norm(bis)   # plane normal for the joint section ~ along leg
        n_joint=(-th+sh); n_joint/=np.linalg.norm(n_joint)
        a_j=sec_area(X,K,n_joint); a_u=sec_area(X,K+th*0.06,th); a_l=sec_area(X,K+sh*0.06,sh)
        if deg==0: rest=dict(j=a_j,u=a_u,l=a_l)
        Lp=np.linalg.norm(X[E[:,0]]-X[E[:,1]],axis=1); rr=Lp[em]/L0[em]
        ni=tri_tri_intersections(X,m.F,pinv,fr)[0]
        res.append({'flex_deg':deg,'joint_section_area_ratio':round(a_j/rest['j'],3) if a_j and rest.get('j') else None,
                    'thigh_6cm_area_ratio':round(a_u/rest['u'],3) if a_u and rest.get('u') else None,'shin_6cm_area_ratio':round(a_l/rest['l'],3) if a_l and rest.get('l') else None,
                    'edge_stretch_max':round(float(rr.max()),3),'edge_compress_min':round(float(rr.min()),3),'edge_p99':round(float(np.percentile(rr,99)),3),'knee_region_self_intersections':int(ni)})
    r['flex']=res; out[s]=r
    print(s,json.dumps({k:v for k,v in r.items() if k!='flex'}),flush=True)
    for q in res: print('  ',q,flush=True)
json.dump(out,open(sys.argv[2],'w'),indent=1)

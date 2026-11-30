"""Compass crate gate check (v5b): crate top vs measured chin, palm contacts/penetration, coat/body clearance on the
posed skinned mesh, forearm level + elbow bend, and mouth/nose occlusion rays for the front view and the game camera."""
import sys, os, json, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
H='/workspace/c1-rig-test/handfix-loom/'
m=load(H+'mobile/c1_coatA_mobile_rigged_v5c.glb'); poses=json.load(open(H+'work/poses.json')); r=json.load(open(H+'work/ik_crate_v5b_report.json'))['crate']
pn=sys.argv[1] if len(sys.argv)>1 else 'crate2h_v5b'; pose=poses[pn]
c=np.array(r['centre_m']); half=np.array(r['size_cm'])/200; chin=r['chin_y_m']
X=skin(m,pose); hands=hand_mask(m,'Left',0)|hand_mask(m,'Right',0)
sd=(np.abs(X-c)-half).max(1)
body=~hands; head=m.dom==m.nm.index('mixamorig:Head') if 'mixamorig:Head' in m.nm else m.dom==m.nm.index('Head')
out={'pose':pn,'crate_top_m':round(c[1]+half[1],4),'crate_centre_m':c.round(4).tolist(),'chin_m':chin,'top_minus_chin_m':round(c[1]+half[1]-chin,4),
     'gate_top_between_chin-0.10_and_chin-0.03':bool(chin-0.10<=c[1]+half[1]<=chin-0.03)}
out['body_non_hand_verts_inside_crate']=int((body&(sd<0)).sum()); out['body_non_hand_min_clearance_mm']=round(float(sd[body].min()*1000),1)
nb=body&(sd<0.01); out['body_verts_within_10mm']=int(nb.sum())
if nb.any():
    names=[m.nm[j].replace('mixamorig:','') for j in m.dom[nb]]; import collections; out['body_within_10mm_by_bone']=dict(collections.Counter(names))
# chest clearance: torso verts (dominant Spine*/Hips/Neck) in the crate's y band and |x|<half_x
tor=np.array(['Spine' in n or 'Hips' in n or 'Neck' in n for n in m.nm])[m.dom]
band=tor&(np.abs(X[:,1]-c[1])<half[1])&(np.abs(X[:,0])<half[0])
out['chest_front_z_in_band_m']=round(float(X[band,2].max()),4); out['crate_back_face_z_m']=round(c[2]-half[2],4)
out['crate_face_to_chest_clearance_cm']=round(float((c[2]-half[2]-X[band,2].max())*100),2)
for s in SIDES:
    hv=hand_mask(m,s,0); palm=(m.dom[hv]==m.nm.index(f'mixamorig:{s}Hand' if f'mixamorig:{s}Hand' in m.nm else f'{s}Hand'))
    d=sd[hv]; out[s]={'pen_max_mm':round(float(max(0,-d.min())*1000),2),'verts_inside_gt1mm':int((d<-0.001).sum()),
        'palm_contact_verts_within_4mm':int(((d>-0.001)&(d<0.004)&palm).sum()),'hand_contact_verts_within_4mm':int(((d>-0.001)&(d<0.004)).sum()),
        'palm_contact_mean_y_m':round(float(X[hv][(d>-0.001)&(d<0.004)&palm][:,1].mean()),4) if ((d>-0.001)&(d<0.004)&palm).any() else None}
    sh=bw=None
    def jp(n): return np.asarray(m.jw[[k for k in m.jw if k.endswith(n)][0]])
    ov=pose_ov(m,pose); inv=np.linalg.inv(m.world(m.meshnode,None,{}))
    P_={n:(inv@m.world(m.J[[i for i,k in enumerate(m.nm) if k.endswith(n)][0]],ov,{}))[:3,3] for n in (f'{s}Arm',f'{s}ForeArm',f'{s}Hand')}
    ua=P_[f'{s}ForeArm']-P_[f'{s}Arm']; fa=P_[f'{s}Hand']-P_[f'{s}ForeArm']
    out[s]['forearm_pitch_deg']=round(float(np.degrees(np.arcsin(fa[1]/np.linalg.norm(fa)))),1)
    out[s]['elbow_bend_deg']=round(float(180-np.degrees(np.arccos(np.clip(-ua@fa/np.linalg.norm(ua)/np.linalg.norm(fa),-1,1)))),1)
    out[s]['elbow_y_m']=round(float(P_[f'{s}ForeArm'][1]),3)
# mouth / nose occlusion: front-most head verts between y 1.55 and 1.72, |x|<0.04
hv=np.where(head&(X[:,1]>1.55)&(X[:,1]<1.72)&(np.abs(X[:,0])<0.04))[0]
zmax=X[hv,2].max(); face=hv[X[hv,2]>zmax-0.03]
def hits(o,d):
    t1=(c-half-o)/d; t2=(c+half-o)/d; tn=np.minimum(t1,t2).max(); tf=np.maximum(t1,t2).min(); return tf>max(tn,0)
gd=np.array([7,11,11.]); gd/=np.linalg.norm(gd)
cam_front=c+np.array([0,0.25,1.1])
out['face_pts_tested']=int(len(face)); out['face_y_range_m']=[round(float(X[face,1].min()),3),round(float(X[face,1].max()),3)]
out['gamecam_rays_blocked']=int(sum(hits(X[i],gd) for i in face))
out['front_view_rays_blocked']=int(sum(hits(X[i],(cam_front-X[i])/np.linalg.norm(cam_front-X[i])) for i in face))
cam_eye=c+np.array([0,0,2.0]); cam_eye[1]=1.62
out['front_eye_level_rays_blocked']=int(sum(hits(X[i],(cam_eye-X[i])/np.linalg.norm(cam_eye-X[i])) for i in face))
print(json.dumps(out,indent=1)); json.dump(out,open(H+f'work/crate_check_{pn}.json','w'),indent=1)

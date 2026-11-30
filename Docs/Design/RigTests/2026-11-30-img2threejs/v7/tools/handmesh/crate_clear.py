import sys,json; sys.path.insert(0,'/workspace/warden-c1v4m/v6-prestage'); from wlib import *
import numpy as np
glb,poses,props,out=sys.argv[1:5]
m=Rig(glb); P=json.load(open(poses)); Q=json.load(open(props)); e=Q['crate']; pose=P[e['pose']]
X=m.skin(pose); g=GLB('/workspace/hl-handfix/HavenlineLevel1/assets/station_kit/cargo_crate.glb'); TP,TF=g.static_mesh_world()
B=m.joint_world(pose,e['bone'])@np.array(e['rel']); TP=(np.c_[TP,np.ones(len(TP))]@B.T)[:,:3]
dn=m.domname.astype(str); allf=np.arange(len(TF))
def dist(V):
    d=signed_dist(X[V],TP,TF,allf,radius=0.5); return d
head=np.where([d in ('Head','HeadTop_End','Neck') for d in dn])[0]
chest=np.where([d in ('Spine1','Spine2') for d in dn])[0]
dh=dist(head); dc=dist(chest)
top=TP[:,1].max(); fwd=np.array([0,0,1.0])
hv=X[head]; face=head[(hv[:,2]>np.percentile(hv[:,2],90))&(hv[:,1]>np.percentile(hv[:,1],20))]
# crate faces: front (toward +z, away from body) and back (toward body)
res={'crate_top_m':round(float(top),4),'crate_bottom_m':round(float(TP[:,1].min()),4),'crate_z_range_m':[round(float(TP[:,2].min()),4),round(float(TP[:,2].max()),4)],
 'lowest_head_neck_vertex_m':round(float(X[head][:,1].min()),4),'lowest_head_vertex_m':round(float(X[[i for i in head if dn[i]!='Neck']][:,1].min()),4),
 'min_head_neck_to_crate_mm':round(float(np.nanmin(np.abs(dh))*1000),1),'min_head_neck_signed_mm':round(float(np.nanmin(dh)*1000),1),
 'min_chest_to_crate_mm':round(float(np.nanmin(np.abs(dc))*1000),1),
 'chest_front_z_m':round(float(X[chest][:,2].max()),4),'crate_near_face_z_m':round(float(TP[:,2].min()),4),
 'crate_near_face_ahead_of_chest_front_mm':round(float((TP[:,2].min()-X[chest][:,2].max())*1000),1),
 'face_region_lowest_y_m':round(float(X[face][:,1].min()),4),'face_region_min_dist_to_crate_mm':round(float(np.nanmin(np.abs(dist(face)))*1000),1),
 'mouth_nose_above_crate_top_mm':round(float((X[face][:,1].min()-top)*1000),1)}
print(json.dumps(res,indent=1)); json.dump(res,open(out,'w'),indent=1)

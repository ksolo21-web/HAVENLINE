"""Socket offsets + H1/H2/section checks from final poses/props (Warden placement: joint_world(pose,bone)@rel)."""
import sys,json,numpy as np
sys.path.insert(0,'/workspace/warden-c1v4m/v6-prestage'); from wlib import *
from scipy.spatial.transform import Rotation as R
V6=sys.argv[1]; P=json.load(open(V6+'/poses.json')); Q=json.load(open(V6+'/props.json')); keys=sys.argv[2].split(',')
m=Rig('/home/box/havenline-private/c1-handmesh-2026-11-30/glb/c1_coatA_mobile_rigged_v7.glb'); dn=m.domname.astype(str)
BUTT={'axe':-0.9520,'pickaxe':-0.9519}; HEAD={'axe':0.0,'pickaxe':0.33}
SEC={('pickaxe','L'):(-0.76,-0.26),('pickaxe','R'):(-0.22,0.30)}; WIN={('axe','L'):(8,34),('axe','R'):(8,34),('pickaxe','L'):(16,30),('pickaxe','R'):(44,59)}
out={}
for k in keys:
    e=Q[k]; tool='pickaxe' if 'pickaxe' in k else 'axe'; sd='L' if '_L' in k else 'R'; side={'L':'Left','R':'Right'}[sd]
    pose=P[e['pose']]; J=m.joint_world(pose,e['bone']); rel=np.array(e['rel']); B=J@rel
    M3=rel[:3,:3]; s=np.cbrt(np.linalg.det(M3)); Rm=M3/s; sv=np.linalg.svd(M3,compute_uv=False)
    bs=np.cbrt(abs(np.linalg.det(J[:3,:3])))     # hand-bone world scale (bone-local unit -> metres)
    X=m.skin(pose); hv=np.where([d.startswith(side+'Hand') for d in dn])[0]; palm=np.where(dn==side+'Hand')[0]
    Xm=(np.c_[X[hv],np.ones(len(hv))]@np.linalg.inv(B).T)[:,:3]; pm=(np.r_[X[palm].mean(0),1]@np.linalg.inv(B).T)[:3]
    tw=B[:3,:3]; sw=np.linalg.svd(tw,compute_uv=False)
    r={'tool':f"res://assets/tools/{tool}-meshy.glb",'hand_bone':e['bone'],'pose':e['pose'],
       'uniform_scale_world':round(float(sw.mean()),6),'world_scale_axis_ratio':round(float(sw.max()/sw.min()),6),
       'rel_matrix_bone_local_4x4_row_major':np.round(rel,6).tolist(),
       'position_in_bone_local_units':np.round(rel[:3,3],6).tolist(),'hand_bone_world_scale':round(float(bs),6),
       'position_m_in_bone_axes':np.round(rel[:3,3]*bs,5).tolist(),
       'rotation_quat_xyzw':np.round(R.from_matrix(Rm).as_quat(),6).tolist(),'rotation_euler_YXZ_deg':np.round(R.from_matrix(Rm).as_euler('YXZ',degrees=True),3).tolist(),
       'scale_in_rel':round(float(s),6),'rel_scale_axis_ratio':round(float(sv.max()/sv.min()),6),
       'palm_centre_from_butt_cm':round(float((pm[1]-BUTT[tool])*sw.mean()*100),1),
       'hand_model_y_range':[round(float(Xm[:,1].min()),3),round(float(Xm[:,1].max()),3)],
       'H1_window_cm':WIN[(tool,sd)],'H2_head_start_model_y':HEAD[tool],'H2_clear':bool(Xm[:,1].max()<HEAD[tool])}
    r['H1_pass']=WIN[(tool,sd)][0]<=r['palm_centre_from_butt_cm']<=WIN[(tool,sd)][1]
    if (tool,sd) in SEC: lo,hi=SEC[(tool,sd)]; r['section_model_y']=[lo,hi]; r['whole_hand_on_section']=bool(Xm[:,1].min()>=lo and Xm[:,1].max()<=hi)
    out[k]=r; print(k,{x:r[x] for x in ('uniform_scale_world','palm_centre_from_butt_cm','hand_model_y_range','H1_pass','H2_clear')},r.get('whole_hand_on_section'))
json.dump(out,open(sys.argv[3],'w'),indent=1)

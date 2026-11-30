#!/usr/bin/env python3
"""Read-only source-surface sections and explicitly estimated rig landmarks.

Surface witnesses are exact barycentric points on the frozen source triangles.
Internal articulation centers are fitting estimates, never encoded anatomy.
"""
from pathlib import Path
import argparse
import hashlib
import json
import sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

from inspect_glb_source import SourceGLB

ROOT=Path(__file__).resolve().parent.parent
TASK='01a011c7-d13a-74a3-aff4-45e8890012d9'
EXPECTED='a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634'


class Surface:
    def __init__(self,path):
        self.path=Path(path)
        self.hash=hashlib.sha256(self.path.read_bytes()).hexdigest()
        assert self.hash==EXPECTED,'The selected source must remain exact.'
        self.model=SourceGLB(path)
        assert len(self.model.j['nodes'])==1
        assert np.array_equal(self.model.globals()[0],np.eye(4))
        primitive=self.model.j['meshes'][0]['primitives'][0]
        self.vertices=self.model.acc(primitive['attributes']['POSITION']).astype(float)
        self.faces=self.model.acc(primitive['indices']).reshape(-1,3).astype(int)
        self.triangles=self.vertices[self.faces]

    def ray(self,point,axis):
        """All exact surface intersections on an axis-aligned line."""
        point=np.array(point,float);other=[i for i in range(3) if i!=axis]
        projected=self.triangles[:,:,other]
        target=point[other]
        ids=np.flatnonzero(((projected.min(1)<=target)&(projected.max(1)>=target)).all(1))
        p=projected[ids]
        v0=p[:,1]-p[:,0];v1=p[:,2]-p[:,0];v2=target-p[:,0]
        det=v0[:,0]*v1[:,1]-v1[:,0]*v0[:,1]
        good=np.abs(det)>1e-14;ids=ids[good];v0=v0[good];v1=v1[good];v2=v2[good];det=det[good]
        b=(v2[:,0]*v1[:,1]-v1[:,0]*v2[:,1])/det
        c=(v0[:,0]*v2[:,1]-v2[:,0]*v0[:,1])/det
        a=1-b-c;good=(a>=-1e-10)&(b>=-1e-10)&(c>=-1e-10)
        ids=ids[good];weights=np.column_stack((a[good],b[good],c[good]))
        positions=np.einsum('vk,vkj->vj',weights,self.triangles[ids])
        result=[{'position':p.tolist(),'face_id':int(i),'vertex_ids':self.faces[i].tolist(),'barycentric':w.tolist()} for p,i,w in zip(positions,ids,weights)]
        result.sort(key=lambda row:row['position'][axis])
        return result

    def section(self,axis,value,roi=None):
        """Intersect real triangles with a coordinate plane; preserve witnesses."""
        tri=self.triangles
        offsets=tri[:,:,axis]-value
        selected=(offsets.min(1)<0)&(offsets.max(1)>0)
        face_ids=np.flatnonzero(selected)
        t=tri[selected];d=offsets[selected]
        points=np.zeros((len(t),2,3));bary=np.zeros((len(t),2,3));count=np.zeros(len(t),int)
        for a,b in [(0,1),(1,2),(2,0)]:
            crosses=d[:,a]*d[:,b]<0
            ids=np.flatnonzero(crosses)
            alpha=d[ids,a]/(d[ids,a]-d[ids,b])
            slot=count[ids]
            points[ids,slot]=t[ids,a]+alpha[:,None]*(t[ids,b]-t[ids,a])
            bary[ids,slot,a]=1-alpha;bary[ids,slot,b]=alpha
            count[ids]+=1
        keep=count==2
        if roi is not None:
            lo,hi=np.array(roi)
            mid=points.mean(1)
            keep&=((mid>=lo)&(mid<=hi)).all(1)
        points=points[keep];bary=bary[keep];face_ids=face_ids[keep]
        if not len(points):return []
        # Duplicate UV seams share exact geometry; rounding only links section
        # endpoints and does not alter any stored surface or source coordinate.
        unique,first,inv=np.unique(np.round(points.reshape(-1,3),7),axis=0,return_index=True,return_inverse=True)
        coords=points.reshape(-1,3)[first]
        edges=inv.reshape(-1,2)
        graph=coo_matrix((np.ones(len(edges)*2),(np.r_[edges[:,0],edges[:,1]],np.r_[edges[:,1],edges[:,0]])),shape=(len(coords),len(coords)))
        number,labels=connected_components(graph,directed=False)
        other=[i for i in range(3) if i!=axis]
        result=[]
        for label in range(number):
            ids=np.flatnonzero(labels==label)
            segments=np.flatnonzero(labels[edges[:,0]]==label)
            p=coords[ids]
            if len(segments)<3:continue
            # A perimeter-weighted center is stable for nonconvex glove shells.
            lengths=np.linalg.norm(points[segments,1]-points[segments,0],axis=1)
            center=np.average(points[segments].mean(1),axis=0,weights=lengths)
            row={'axis':axis,'value':float(value),'center':center.tolist(),'bounds':[p.min(0).tolist(),p.max(0).tolist()],'perimeter':float(lengths.sum()),'segment_count':len(segments),'face_ids':face_ids[segments].tolist(),'segments':points[segments].tolist(),'barycentric_endpoints':bary[segments].tolist(),'center_method':'perimeter-weighted mean of exact triangle-plane segment midpoints; fitting estimate, not an anatomical joint'}
            result.append(row)
        result.sort(key=lambda row:row['perimeter'],reverse=True)
        return result


def summarize(rows):
    return [{k:v for k,v in row.items() if k not in ['segments','face_ids','barycentric_endpoints']} for row in rows]


def body_landmarks(surface,out):
    """Fit pivots to observed garment/core centerlines, with honest uncertainty."""
    s=surface;landmarks={}
    def add(name,position,parent,method,uncertainty=.02,role='fitted_joint',axis=2):
        p=np.array(position,float)
        hits=s.ray(p,axis)
        lower=[h for h in hits if h['position'][axis]<=p[axis]]
        upper=[h for h in hits if h['position'][axis]>=p[axis]]
        witness={'line_axis':axis,'hits':hits,'nearest_below':lower[-1] if lower else None,'nearest_above':upper[0] if upper else None}
        landmarks[name]={'position':p.tolist(),'parent':parent,'role':role,'method':method,'estimated_uncertainty_radius_source_units':uncertainty,'surface_witness':witness,'confidence':'medium' if uncertainty<=.025 else 'low_to_medium'}
    center_x=-.0005
    add('Root',[center_x,float(s.vertices[:,1].min()),0],None,'Source floor, global control only; not an anatomical point.',0,role='global_control')
    add('Hips',[center_x,-.025,-.005],'Root','Pelvis fitting pivot above observed crotch and below belt. Hidden pelvis articulation cannot be recovered exactly from the clothed shell.',.03)
    for name,y,parent in [('Spine',.14,'Hips'),('Chest',.33,'Spine')]:
        row=s.section(1,y)[0];p=row['center'];p[0]=center_x
        add(name,p,parent,'Perimeter-weighted torso cross-section center at selected longitudinal fitting station; torso articulation station is a rigging estimate.',.025)
    add('UpperChest',[center_x,.475,-.03],'Chest','Central upper-torso pivot between measured shoulder surface centers, avoiding rear hood centroid bias.',.025)
    add('Neck',[center_x,.595,-.015],'UpperChest','Neck under scarf/hood: hidden pivot estimated from the head and torso axes, not from the hood outer centroid.',.035)
    add('Head',[center_x,.685,.005],'Neck','Base-of-head pivot estimated between chin/head and covered neck; rigid head endpoint supplied separately.',.025)
    add('HeadEnd',[center_x,.93,-.015],'Head','Rigid head orientation endpoint near crown; not an anatomical articulation.',.01,role='orientation_endpoint')
    for sign,side in [(1,'L'),(-1,'R')]:
        add('Clavicle.'+side,[center_x+sign*.08,.488,-.03],'UpperChest','Clavicle root estimated on upper chest axis; under clothing.',.025)
        for name,station,parent in [('UpperArm',.23,'Clavicle'),('Forearm',.435,'UpperArm'),('Hand',.65,'Forearm')]:
            rows=s.section(0,sign*station)
            row=next(r for r in rows if .3<r['center'][1]<.56)
            p=row['center']
            add(name+'.'+side,p,parent+'.'+side,'Measured arm/wrist section center; longitudinal shoulder/elbow/wrist station chosen from actual sleeve/cuff extent. Articulation center is fitted, not encoded.',.018 if name!='UpperArm' else .025,axis=1)
        row=s.section(0,sign*.72)[0]
        add('Palm.'+side,row['center'],'Hand.'+side,'Measured palm cross-section center, helper for hand frame; not an additional wrist articulation.',.012,role='orientation_endpoint',axis=1)
        leg_upper=s.section(1,-.15)
        hiprow=next(r for r in leg_upper if np.sign(r['center'][0])==sign)
        hip=[hiprow['center'][0],-.025,-.005]
        add('UpperLeg.'+side,hip,'Hips','Hip lateral center taken from real upper-thigh section; hidden hip height fitted above crotch beneath coat.',.035)
        knee_rows=s.section(1,-.36)
        knee=next(r['center'].copy() for r in knee_rows if np.sign(r['center'][0])==sign)
        knee[2]-=.015
        add('LowerLeg.'+side,knee,'UpperLeg.'+side,'Actual knee-pad center station and leg section center, shifted 0.015 posteriorly to reduce protruding pad bias; hidden hinge is an estimate.',.025)
        shaft=next(r['center'] for r in s.section(1,-.70) if np.sign(r['center'][0])==sign)
        ankle=[shaft[0],-.80,shaft[2]]
        add('Foot.'+side,ankle,'LowerLeg.'+side,'Ankle fitting point follows measured boot-shaft axis down to foot/shaft transition; forefoot protrusion excluded from axis.',.025)
        rows=s.section(2,.125,roi=([-1,-1,-1],[1,-.78,1]))
        row=next(r for r in rows if np.sign(r['center'][0])==sign)
        add('Toe.'+side,row['center'],'Foot.'+side,'Forefoot fitting pivot at observed boot-ball region; boot shell hides anatomical metatarsal joints.',.02)
        mask=(s.vertices[:,0]*sign>0)&(s.vertices[:,1]<-.8)
        ids=np.flatnonzero(mask);vertex_id=int(ids[np.argmax(s.vertices[ids,2])]);tip=s.vertices[vertex_id]
        add('ToeEnd.'+side,tip,'Toe.'+side,'Exact farthest-forward original boot surface vertex; orientation endpoint, not hidden toe articulation.',0,role='surface_endpoint')
        landmarks['ToeEnd.'+side]['exact_surface_vertex_id']=vertex_id
    for name,row in landmarks.items():
        if row['parent'] is not None:
            row['rest_parent_distance']=float(np.linalg.norm(np.array(row['position'])-np.array(landmarks[row['parent']]['position'])))
    report={'source_sha256':s.hash,'source_task_id':TASK,'status':'BODY FITTING LANDMARKS READY; hidden joint centers are estimates, not exact encoded anatomy. Detailed hand fitting and web evidence are in the separate hand report.','coordinate_system':{'space':'original glTF local/world; source node matrix identity','up':[0,1,0],'front':[0,0,1],'anatomical_left':[1,0,0],'gltf_to_blender_rows':[[1,0,0],[0,0,-1],[0,1,0]],'source_floor_y':float(s.vertices[:,1].min())},'landmarks':landmarks,'limits':['No source geometry edited.','Center coordinates are deterministic fitting proposals, not known biological joint positions.','Outer coat/scarf/boots hide internal anatomy. Surface rays are traceable witnesses, not a watertight-inside proof.','Left/right axes refer to the character, not screen sides.'],'source_unchanged':hashlib.sha256(s.path.read_bytes()).hexdigest()==s.hash}
    (out/'body-landmarks.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({'body_landmarks':str(out/'body-landmarks.json'),'count':len(landmarks),'source_unchanged':report['source_unchanged']}))
    return report


def write_combined(body,hands,out):
    landmarks={k:dict(v) for k,v in body['landmarks'].items()}
    for side,hand in hands['hands'].items():
        for digit,data in hand['digits'].items():
            parent='Hand.'+side
            for joint,row in data['joints'].items():
                name=digit.capitalize()+joint+'.'+side
                landmarks[name]=dict(row,parent=parent,digit=digit,side=side)
                parent=name
    for web in hands['digit_web_analysis']:
        root=web['MCP_station_used'];tip=web['shorter_tip_outward_station'];boundary=web['last_connected_surface_section_outward_station']
        web['bridge_fraction_with_MCP_plus_minus_0_008_source_unit_uncertainty']=[(boundary-root-.008)/(tip-root-.008),(boundary-root+.008)/(tip-root+.008)]
    combined={'source_sha256':body['source_sha256'],'source_task_id':TASK,'status':'LOCAL SKELETON FITTING INPUT; NO SKIN OR MOTION APPROVAL','coordinate_system':body['coordinate_system'],'landmarks':landmarks,'recommended_deforming_joint_names':[name for name,row in landmarks.items() if row['role']=='fitted_joint'],'nondeforming_endpoint_or_control_names':[name for name,row in landmarks.items() if row['role']!='fitted_joint'],'source_witness_reports':['body-landmarks.json','hand-landmarks-and-webs.json','web-boundary-exact-sections.json'],'critical_source_finding':'All four glove-finger lobes remain connected far into the distal finger regions. Individual finger spread/curl must be tested; source-preserving geometry alone does not establish independent articulation.','digit_web_analysis':hands['digit_web_analysis'],'no_source_edits':True}
    (out/'anatomical-landmarks.json').write_text(json.dumps(combined,indent=2)+'\n')
    print(json.dumps({'combined':str(out/'anatomical-landmarks.json'),'total_points':len(landmarks),'fitted_deforming_joints':len(combined['recommended_deforming_joint_names'])}))


def hand_landmarks(surface,out):
    s=surface
    seeds={'index':.007,'middle':-.027,'ring':-.064,'little':-.098}
    roots={'index':.755,'middle':.756,'ring':.753,'little':.746}
    hands={};webs=[];witness_sections={}
    def ray_center(x,z):
        hits=[h for h in s.ray([x,.45,z],1) if .35<h['position'][1]<.52]
        assert len(hits)>=2,(x,z,'missing hand surface bracket')
        return [x,(hits[0]['position'][1]+hits[-1]['position'][1])/2,z],hits
    def frame(a,b):
        forward=np.array(b)-a;forward/=np.linalg.norm(forward)
        palm=np.array([0.,-1.,0.]);curl=np.cross(forward,palm);curl/=np.linalg.norm(curl)
        palmar=np.cross(curl,forward)
        return {'bone_forward_world':forward.tolist(),'positive_flexion_axis_world':curl.tolist(),'positive_flexion_toward_world':palmar.tolist(),'bone_frame_columns_xyz':np.column_stack((curl,forward,palmar)).tolist(),'frame_convention':'Right-handed frame; local +Y follows the bone, local +Z points toward the palmar half-plane; positive rotation around local +X flexes toward the palm. This is a fit convention requiring motion review.'}
    for sign,side in [(1,'L'),(-1,'R')]:
        digits={}
        for name,zseed in seeds.items():
            mask=(s.vertices[:,0]*sign>.75)&(s.vertices[:,1]>.35)&(np.abs(s.vertices[:,2]-zseed)<.009)
            ids=np.flatnonzero(mask);tipid=int(ids[np.argmax(s.vertices[ids,0]*sign)]);tip=s.vertices[tipid]
            base=roots[name];length=abs(tip[0])-base
            joints={}
            for label,fraction in [('MCP',0),('PIP',.43),('DIP',.76)]:
                station=base+length*fraction
                z=zseed+(tip[2]-zseed)*fraction
                p,hits=ray_center(sign*station,z)
                joints[label]={'position':p,'role':'fitted_joint','longitudinal_fraction_MCP_to_tip':fraction,'surface_witnesses':hits,'estimated_uncertainty_radius_source_units':.008 if label=='MCP' else .006,'confidence':'medium_for_surface_center_low_for_hidden_joint_station','method':'Transverse center bracketed by actual palmar/dorsal source intersections. MCP station follows observed proximal digit groove region; PIP/DIP fractions are explicit rig fitting assumptions, not encoded knuckle anatomy.'}
            joints['tip']={'position':tip.tolist(),'role':'exact_surface_endpoint','vertex_id':tipid,'estimated_uncertainty_radius_source_units':0,'method':'Original vertex with greatest outward X within the distal branch center band; exact source coordinate.'}
            for a,b in [('MCP','PIP'),('PIP','DIP'),('DIP','tip')]:joints[a]['rest_frame']=frame(joints[a]['position'],joints[b]['position'])
            digits[name]={'joints':joints,'observed_branch_center_z':zseed,'MCP_to_tip_length_source_units':float(np.linalg.norm(tip-np.array(joints['MCP']['position']))),'axis_MCP_to_tip_length_source_units':float(length),'independent_articulation_status':'UNTESTED; neighboring digit surface bridges require deformation review.'}
        # Use the two isolated distal thumb cross-sections for its real direction.
        thumb_sections=[]
        for station in [.74,.76]:
            rows=s.section(0,sign*station)
            row=next(r for r in rows if r['center'][2]>.04 and .37<r['center'][1]<.45)
            thumb_sections.append(row)
        tangent=np.array(thumb_sections[1]['center'])-thumb_sections[0]['center'];tangent/=np.linalg.norm(tangent)
        mask=(s.vertices[:,0]*sign>.705)&(s.vertices[:,1]>.38)&(s.vertices[:,1]<.44)&(s.vertices[:,2]>.04)
        ids=np.flatnonzero(mask);tipid=int(ids[np.argmax(s.vertices[ids]@tangent)]);tip=s.vertices[tipid]
        joints={}
        for label,station,z in [('CMC',.683,.025),('MCP',.714,.045),('IP',.745,.059)]:
            p,hits=ray_center(sign*station,z)
            joints[label]={'position':p,'role':'fitted_joint','surface_witnesses':hits,'estimated_uncertainty_radius_source_units':.01 if label=='CMC' else .007,'confidence':'medium_for_branch_axis_low_for_hidden_joint_station','method':'Fitted thumb chain follows the separate real thumb branch. CMC/MCP/IP stations are fitting assumptions; transverse position is bracketed by source surface rays.'}
        joints['tip']={'position':tip.tolist(),'role':'exact_surface_endpoint','vertex_id':tipid,'estimated_uncertainty_radius_source_units':0,'method':'Original branch vertex furthest along direction measured from two isolated distal thumb cross-sections.'}
        for a,b in [('CMC','MCP'),('MCP','IP'),('IP','tip')]:joints[a]['rest_frame']=frame(joints[a]['position'],joints[b]['position'])
        digits['thumb']={'joints':joints,'observed_distal_axis':tangent.tolist(),'thumb_anatomy_names':'CMC, MCP, IP, tip; thumb has no PIP/DIP pair.','independent_articulation_status':'UNTESTED. Opposition also needs reviewed secondary rotation; the supplied palmar flexion frame alone is not functional approval.'}
        hands[side]={'side':('anatomical left (+X)' if sign==1 else 'anatomical right (-X)'),'palm_normal_world':[0,-1,0],'palm_normal_evidence':'Actual top/underside textured mesh views: dorsal glove surface is +Y, palm surface is -Y.','digits':digits}
        for first,second in [('index','middle'),('middle','ring'),('ring','little')]:
            zfirst,zsecond=seeds[first],seeds[second]
            lo=max(roots[first],roots[second]);short_tip=min(abs(digits[first]['joints']['tip']['position'][0]),abs(digits[second]['joints']['tip']['position'][0]))
            def shared(station,retain=False):
                rows=[r for r in s.section(0,sign*station) if .35<r['center'][1]<.52]
                labels=[]
                for z in [zfirst,zsecond]:
                    matches=[i for i,r in enumerate(rows) if r['bounds'][0][2]-1e-7<=z<=r['bounds'][1][2]+1e-7]
                    labels.append(matches[0] if matches else None)
                yes=labels[0] is not None and labels[0]==labels[1]
                if retain:witness_sections[f'{side}_{first}_{second}_{station:.8f}']=rows
                return yes
            stations=np.linspace(lo,short_tip-.0005,120)
            flags=[shared(x) for x in stations]
            last=max(i for i,f in enumerate(flags) if f)
            assert last<len(stations)-1,'No resolved distal separation before tip.'
            a,b=stations[last],stations[last+1]
            for _ in range(15):
                mid=(a+b)/2
                if shared(mid):a=mid
                else:b=mid
            boundary=(a+b)/2
            shared(boundary-.0001,True);shared(boundary+.0001,True)
            candidate_ids=np.flatnonzero((np.abs(s.vertices[:,0]*sign-boundary)<1e-6)&(s.vertices[:,2]>=min(zfirst,zsecond)-.015)&(s.vertices[:,2]<=max(zfirst,zsecond)+.015)&(s.vertices[:,1]>.35))
            assert len(candidate_ids)>0,'A precise source vertex witness is required for the final contour split.'
            cleft_id=int(candidate_ids[np.argmin(np.abs(s.vertices[candidate_ids,0]*sign-boundary))])
            cleft=s.vertices[cleft_id]
            cleft_record={'position':cleft.tolist(),'original_vertex_ids':candidate_ids.tolist(),'incident_original_face_ids':np.flatnonzero(np.isin(s.faces,candidate_ids).any(1)).tolist(),'distance_to_bisection_axis_station_source_units':float(abs(cleft[0]*sign-boundary)),'tip_to_cleft_euclidean_distances_source_units':{name:float(np.linalg.norm(np.array(digits[name]['joints']['tip']['position'])-cleft)) for name in [first,second]},'MCP_PIP_DIP_to_cleft_euclidean_distances_source_units':{name:{joint:float(np.linalg.norm(np.array(digits[name]['joints'][joint]['position'])-cleft)) for joint in ['MCP','PIP','DIP']} for name in [first,second]},'meaning':'Exact original surface vertex at the last shared transverse-contour split. Euclidean distances to this observed cleft are not nearest-surface clearance or penetration depths.'}
            zplane=(zfirst+zsecond)/2
            bridge_samples=[]
            for fraction in [.25,.5,.75]:
                station=lo+(boundary-lo)*fraction
                hits=[h for h in s.ray([sign*station,.45,zplane],1) if .35<h['position'][1]<.52]
                values=sorted(set(round(h['position'][1],8) for h in hits))
                bridge_samples.append({'outward_station':float(station),'between_digit_z':float(zplane),'ray_surface_hits':hits,'unique_y_intersections':values,'outer_surface_thickness_source_units':float(values[-1]-values[0]) if len(values)>=2 else None})
            webs.append({'side':side,'adjacent_digits':[first,second],'MCP_station_used':float(lo),'shorter_tip_outward_station':float(short_tip),'last_connected_surface_section_outward_station':float(boundary),'longitudinal_boundary_resolution_source_units':float(b-a),'bridge_extent_from_MCP_source_units':float(boundary-lo),'shorter_digit_axis_length_from_common_MCP_source_units':float(short_tip-lo),'bridge_fraction_of_shorter_digit_axis':float((boundary-lo)/(short_tip-lo)),'remaining_distal_free_axis_length_source_units':float(short_tip-boundary),'exact_distal_cleft_surface_witness':cleft_record,'method':'120 whole-branch transverse sections plus bisection of final shared-contour transition; sections connect only at matching geometric endpoints rounded to 1e-7 source units. Nonzero inter-digit ray thickness is supplied separately, avoiding inference from silhouette alone.','bridge_samples':bridge_samples,'classification':'Surface connectivity extends into distal finger regions beyond the proposed PIP/DIP stations. Independent digit spreading is a material risk; motion test required before deciding whether a copy-only geometry repair is necessary.'})
    report={'source_sha256':s.hash,'source_task_id':TASK,'coordinate_system':'Original glTF, identity node transform: +Y up, +Z front, +X anatomical left.','status':'FITTING PROPOSAL, NOT ARTICULATION APPROVAL','hands':hands,'digit_web_analysis':webs,'preservation':'Original vertices, faces, UVs, normals, materials and image bytes untouched. Exact surface witnesses use original vertex IDs/triangle barycentrics.','source_unchanged':hashlib.sha256(s.path.read_bytes()).hexdigest()==s.hash}
    (out/'hand-landmarks-and-webs.json').write_text(json.dumps(report,indent=2)+'\n')
    (out/'web-boundary-exact-sections.json').write_text(json.dumps(witness_sections)+'\n')
    print(json.dumps({'hand_landmarks':str(out/'hand-landmarks-and-webs.json'),'joint_points':40,'adjacent_web_measurements':len(webs),'source_unchanged':report['source_unchanged']}))
    return report


def main():
    ap=argparse.ArgumentParser();ap.add_argument('--source',type=Path,default=ROOT/'source'/(TASK+'.glb'));ap.add_argument('--out',type=Path,default=ROOT/'evidence/anatomy_fit');ap.add_argument('--explore',action='store_true');ap.add_argument('--hands',action='store_true');args=ap.parse_args()
    s=Surface(args.source);args.out.mkdir(parents=True,exist_ok=True)
    body=body_landmarks(s,args.out)
    if args.hands:
        hands=hand_landmarks(s,args.out)
        write_combined(body,hands,args.out)
    sections={}
    for x in [.2,.25,.3,.35,.4,.45,.5,.55,.6,.65,.68,.7,.72,.74,.75,.76,.77,.78,.79,.80,.81,.82,.83,.84,.85]:
        sections[f'x={x}']=summarize(s.section(0,x))
    for y in [-.88,-.8,-.7,-.65,-.6,-.55,-.5,-.45,-.4,-.35,-.3,-.25,-.2,-.15,-.1,0,.1,.2,.3,.4,.5,.6,.65,.7,.75,.8]:
        sections[f'y={y}']=summarize(s.section(1,y))
    report={'source_sha256':s.hash,'coordinate_system':'+Y up, +Z front; source node matrix is identity; +X is the character anatomical left in the frontal view.','sections':sections}
    (args.out/'section-exploration.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({'report':str(args.out/'section-exploration.json'),'source_sha256':s.hash,'sections':len(sections)}))


if __name__=='__main__':main()

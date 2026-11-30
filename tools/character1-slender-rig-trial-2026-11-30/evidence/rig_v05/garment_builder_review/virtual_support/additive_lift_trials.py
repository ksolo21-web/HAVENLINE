#!/usr/bin/env python3
"""Bounded additive coat lifts on frozen C; no source or rig mutations."""
from pathlib import Path
import collections
import gzip
import json
import sys
import time
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from scan_virtual_c_walk import ROOT, HERE, RIG_HASH, GLB, C, sha, write
import conservative_aabb

OUT=HERE/'additive_lift'
CASES=[('Run',.2,'a0fbedcc2498974a53fbbc9aefa440e7f1d00ea61bef599565d3ec9443b3d5ac'),
       ('Run',.6,'655667396b8b162e6e133bce8c2afa4d8f3ee7d6b344a8630f64f5d8e540d4b0'),
       ('Walk',.3,'a79a738ecbdc1b5a90c48fb63c1e44ca6348bb31a03e7590e4a6c7af44d60a6f'),
       ('Walk',.72,'84a8ad6acf321d7671be726d4ec913f57ff79fc2eee2625511d5ec95ef40889b')]


def smoothstep(x):
    t=np.clip(x,0,1)
    return t*t*(3-2*t)


def main():
    OUT.mkdir(exist_ok=True)
    model=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb')
    assert sha(model.path)==RIG_HASH
    field_path=HERE/'C_virtual_weight_field.npz'
    assert sha(field_path)=='96507fccf18c3ac537b051a07199f5bb42524c7463bee534845cd23b3a3cd141'
    w=np.load(field_path);b=np.load(ROOT/'local_rig/repaired_rig_v03_correctives/bind_mesh.npz')
    p=b['positions'];tri=b['triangles'];n=len(p);f=model.faces
    assert np.array_equal(p,w['positions'])
    mapping=w['original_to_unique'];valid=mapping>=0;free=w['free_mask'];ref=b['referenced_original']
    representative=np.full(n,len(mapping),np.int64);np.minimum.at(representative,mapping[ref],ref)
    edges=np.unique(np.sort(np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]]),axis=1),axis=0)
    lengths=np.linalg.norm(p[edges[:,0]].astype(float)-p[edges[:,1]],axis=1)
    a,z=edges[:,0],edges[:,1]
    graph=coo_matrix((np.r_[lengths,lengths],(np.r_[a,z],np.r_[z,a])),shape=(n,n)).tocsr()
    boundary=np.unique(edges[free[edges].sum(1)==1]);boundary=boundary[~free[boundary]]
    distance=dijkstra(graph,directed=False,indices=boundary,min_only=True)
    distance[~free]=0
    mask=smoothstep(distance/.060).astype(np.float32)
    assert np.count_nonzero(mask[~free])==0
    fullmask=np.zeros(len(model.pos));fullmask[valid]=mask[mapping[valid]]
    affected_vertices=fullmask>0;affected_faces=affected_vertices[f].any(1)
    cols=np.unique(w['joints'][free][w['weights'][free]>1e-8])
    assert [str(w['joint_names'][i]) for i in cols]==['Hips','Spine','UpperLeg.L','UpperLeg.R']
    mask_path=OUT/'lift-mask-60mm.npz'
    np.savez_compressed(mask_path,positions=p,lift_mask=mask,free_mask=free,
                        boundary_distance=distance,original_to_unique=mapping,
                        source_joint_columns=cols,source_joint_names=w['joint_names'][cols])
    jumps=np.abs(mask[edges[:,0]].astype(float)-mask[edges[:,1]])
    selected=free[edges].any(1);ae=edges[selected];rl=lengths[selected];eligible=rl>=.001
    clips={x['name']:i for i,x in enumerate(model.j['animations'])}
    nodes={model.j['nodes'][i]['name']:i for i in model.skin['joints']}
    report={'status':'VIRTUAL_ADDITIVE_LIFT_PROPOSALS_NOT_EXPORTED_RIGS','approval':False,
            'base_rig_sha256':RIG_HASH,'base_field_sha256':sha(field_path),
            'mask_sha256':sha(mask_path),
            'equation':'P_trial = P_C + lift_mask * activation * amplitude * (R_Hips @ [0,1,0]); C base weights/transforms remain intact. Normals stay C normals, matching translation-only helper copies with identical linear skin matrices.',
            'mask_method':'Source-edge geodesic distance to fixed C boundary; smoothstep(distance/.060), exact zero outside free rows. This is a C1 scalar distance profile sampled on the unchanged source mesh.',
            'activation':'Per thigh smoothstep((Hips-frame forward flexion degrees -40)/30); common coat activation=1-(1-left)*(1-right). Source rest and both tested Walk poses yield exactly0.',
            'source_joint_columns':cols.tolist(),'source_joint_names':w['joint_names'][cols].tolist(),
            'maximum_adjacent_mask_jump':float(jumps.max()),
            'maximum_adjacent_mask_gradient_per_m':float(np.max(jumps/np.maximum(lengths,1e-12))),
            'active_welded_rows':int((mask>0).sum()),'active_face_count':int(affected_faces.sum()),
            'poses':[]}
    write(OUT/'trial-report.json',report)
    known=np.array([(70574,98484),(67289,95283),(83107,94267),(67981,98485),(67759,99177)],np.int64)
    known.sort(axis=1)
    for clip,sample,digest in CASES:
        source=HERE/f'C_{clip}_{sample:.3f}_surface.npz'
        assert sha(source)==digest
        data=np.load(source);base=data['positions'];normals=data['normals']
        assert np.array_equal(data['faces'],f)
        g=model.globals(clips[clip],sample);rotation=g[nodes['Hips']][:3,:3]
        angles=[]
        for side in ['L','R']:
            vector=g[nodes['LowerLeg.'+side]][:3,3]-g[nodes['UpperLeg.'+side]][:3,3]
            vector=np.linalg.solve(rotation,vector)
            angles.append(float(np.degrees(np.arctan2(vector[2],-vector[1]))))
        per_side=smoothstep((np.array(angles)-40)/30)
        activation=float(1-np.prod(1-per_side))
        for mm in [5,10,15]:
            start=time.monotonic();offset=rotation@np.array([0,mm/1000,0.])
            posed=base+fullmask[:,None]*(activation*offset)
            assert np.array_equal(posed[~affected_vertices],base[~affected_vertices])
            tag=f'D{mm:02d}_{clip}_{sample:.3f}'
            out=OUT/tag;out.mkdir(exist_ok=True)
            npz=out/'surface.npz';np.savez_compressed(npz,positions=posed,normals=normals,faces=f)
            if activation==0:
                assert np.array_equal(posed,base)
                original_report=json.loads((HERE/'C_walk_collision'/f'C_Walk_{sample:.3f}_report.json').read_text())
                events=None;stats=original_report['stats'];total=original_report['whole_mesh_event_count'];scope_count=0
                top=[];scan_kind='EXACT_POSE_EQUALITY_REUSES_C_WHOLE_MESH_SCAN'
                old=0;known_hits=[]
            else:
                pairs=conservative_aabb.proposals(posed,f,np.ones(len(f),bool),eps=C.EPS)
                events={};stats={}
                for offseti in range(0,len(pairs),30000):
                    found,counts=C.narrow(posed,f,pairs[offseti:offseti+30000],affected_faces)
                    events.update(found)
                    for key,value in counts.items():stats[key]=stats.get(key,0)+int(value)
                with gzip.open(out/'whole-mesh-events.json.gz','wt') as stream:json.dump(list(events.values()),stream)
                scope=[e for e in events.values() if affected_faces[e['face_a']] or affected_faces[e['face_b']]]
                scope_count=len(scope);total=len(events)
                with gzip.open(ROOT/f'critic_evidence/rig_v05/virtual_coat_c/C_Run_{sample:.3f}_events.json.gz','rt') as stream:old_events=json.load(stream)
                old=len(old_events)
                top=sorted(scope,key=lambda e:(e['coplanar_overlap_area_m2'],e['intersection_length_m']),reverse=True)[:20]
                for e in top:
                    e['source_triangles']=[model.pos[f[e[key]]].tolist() for key in ['face_a','face_b']]
                    e['posed_triangles']=[posed[f[e[key]]].tolist() for key in ['face_a','face_b']]
                write(out/'top-affected-witnesses.json',top)
                direct,_=C.narrow(posed,f,known,np.ones(len(f),bool));known_hits=[list(k) for k in direct]
                scan_kind='FULL_WHOLE_MESH_CONSERVATIVE_FLOAT64_BOTH_DIRECTIONS_AND_COPLANAR'
            pw=posed[representative];pl=np.linalg.norm(pw[ae[:,0]]-pw[ae[:,1]],axis=1)
            ext=pl-rl;ratio=pl/np.maximum(rl,1e-30);worst=int(np.argmax(ext))
            row={'name':tag,'clip':clip,'time_s':sample,'amplitude_mm':mm,
                 'flexion_degrees':angles,'activation':activation,'hips_up_world_direction':rotation[:,1].tolist(),
                 'maximum_actual_lift_m':float(np.linalg.norm(posed-base,axis=1).max()),
                 'surface_sha256':sha(npz),'collision_scan':scan_kind,'stats':stats,
                 'whole_mesh_event_count':total,'affected_region_event_count':scope_count,
                 'base_C_affected_event_count':old,'known_pairs_still_intersecting':known_hits,
                 'max_edge_extension_m':float(ext.max()),'max_edge_ratio_for_rest_at_least_1mm':float(ratio[eligible].max()),
                 'worst_edge_original_rows':representative[ae[worst]].tolist(),
                 'worst_edge_rest_length_m':float(rl[worst]),'worst_edge_posed_length_m':float(pl[worst]),
                 'outside_mask_pose_bytes_exact':True,'elapsed_s':time.monotonic()-start}
            write(out/'report.json',row);report['poses'].append(row);write(OUT/'trial-report.json',report)
            print(json.dumps(row),flush=True)
    assert sha(model.path)==RIG_HASH
    report['frozen_glb_unchanged']=True
    write(OUT/'trial-report.json',report)


if __name__=='__main__':main()

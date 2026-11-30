#!/usr/bin/env python3
"""Virtual garment support trials on frozen v05; never edits the rig GLB."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import sys
from types import SimpleNamespace
import numpy as np
from scipy.sparse import coo_matrix,diags
from scipy.sparse.linalg import splu

OUT=Path(__file__).resolve().parent
ROOT=OUT.parents[3]
sys.path.insert(0,'/home/agent/.codex/skills/remote-skills/skill-6a9d730d8f088191adfd4c13f733409d/scripts')
import render_glb as r
EXPECTED='52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'


def main():
    ap=argparse.ArgumentParser();ap.add_argument('--mode',choices=['thigh','harmonic'],required=True);args=ap.parse_args()
    path=ROOT/'local_rig/character1-slender-rig-v05.glb'
    assert hashlib.sha256(path.read_bytes()).hexdigest()==EXPECTED
    model=r.GLB(path);bind=np.load(ROOT/'local_rig/repaired_rig_v03_correctives/bind_mesh.npz')
    p=bind['positions'];tri=bind['triangles'];mapping=bind['original_to_unique'];ref=bind['referenced_original'];n=len(p)
    representative=np.full(n,len(mapping),np.int64);np.minimum.at(representative,mapping[ref],ref)
    assert np.array_equal(model.pos[representative],p)
    mask=np.load(ROOT/'evidence/garment_fit/garment-mask-v01.npz');control=mask['control_weight']
    names=[model.j['nodes'][i]['name'] for i in model.skin['joints']];ni={s:i for i,s in enumerate(names)}
    edges=np.unique(np.sort(np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]]),axis=1),axis=0)
    free=control>0;new_joints=model.joints.copy();new_weights=model.weights.copy();method={}
    if args.mode=='harmonic':
        visibility=np.load(OUT/'hidden_return_visibility.npz');assert np.array_equal(visibility['positions'],p)
        belt=np.zeros(n,bool);belt[mask['protected_welded_ids']]=True;belt&=p[:,1]>.020
        free=((control>0)|visibility['hidden'])&(p[:,1]>-.18)&(p[:,1]<.13)&~belt
        lengths=np.linalg.norm(p[edges[:,0]].astype(float)-p[edges[:,1]],axis=1)
        conductance=1/np.maximum(lengths,1e-5);a=edges[:,0];b=edges[:,1]
        adj=coo_matrix((np.r_[conductance,conductance],(np.r_[a,b],np.r_[b,a])),shape=(n,n)).tocsr()
        lap=diags(np.asarray(adj.sum(1)).ravel())-adj
        base=np.zeros((n,len(names)))
        for k in range(4):np.add.at(base,(np.arange(n),model.joints[representative,k]),model.weights[representative,k])
        result=base.copy();result[free]=splu(lap[free][:,free].tocsc()).solve(-lap[free][:,~free]@base[~free])
        assert result.min()>-1e-9 and np.max(np.abs(result.sum(1)-1))<1e-6
        result=np.clip(result,0,1)
        order=np.argsort(result,axis=1)[:,-4:][:,::-1];weights=np.take_along_axis(result,order,axis=1)
        discarded=1-weights.sum(1);weights/=weights.sum(1,keepdims=True)
        valid=np.flatnonzero(mapping>=0);changed_original=valid[free[mapping[valid]]]
        new_joints[changed_original]=order[mapping[changed_original]]
        new_weights[changed_original]=weights[mapping[changed_original]]
        assert np.array_equal(new_joints[~np.isin(np.arange(len(mapping)),changed_original)],model.joints[~np.isin(np.arange(len(mapping)),changed_original)])
        method={'description':'Virtual C: positive surface harmonic interpolation of the complete existing body skin field across coat and radially occluded proximal returns. Every outside row remains frozen. Hem offsets lose support naturally because all fixed boundary hem weights are zero.','free_welded_rows':int(free.sum()),'added_occluded_zero_mask_rows':int((free&(control==0)).sum()),'free_bounds':[p[free].min(0).tolist(),p[free].max(0).tolist()],
                'max_top4_discarded_mass':float(discarded[free].max()),'protected_belt_rows_changed':int((free&belt).sum()),'visible_zero_mask_rows_changed':int((free&(control==0)&~visibility['hidden']).sum()),'knees_boots_rows_changed':int((free&(p[:,1]<=-.18)).sum()),'remaining_hem_weight_max':float(result[:,[i for i,s in enumerate(names) if 'Hem.' in s]].max())}
        encoded_joints=model.acc(model.primitive['attributes']['JOINTS_0'])[representative]
        encoded_weights=model.weights[representative]
        packed_joints=encoded_joints.copy();packed_weights=encoded_weights.copy()
        packed_joints[free]=order[free];packed_weights[free]=weights[free]
        assert packed_joints[~free].tobytes()==encoded_joints[~free].tobytes()
        assert packed_weights[~free].tobytes()==encoded_weights[~free].tobytes()
        method['outside_region_joint_and_weight_rows_byte_exact']=True
        np.savez_compressed(OUT/'C_virtual_weight_field.npz',positions=p,free_mask=free,joints=packed_joints,weights=packed_weights,
                            old_joints=encoded_joints,old_weights=encoded_weights,joint_names=np.array(names),original_to_unique=mapping)
    else:
        changed_original=np.flatnonzero((mapping>=0)&np.isin(mapping,np.flatnonzero(free)))
        method={'description':'Virtual B: unchanged v05 weights; replace each hem skin matrix with its same-side UpperLeg matrix. No extra offset.'}
    print(json.dumps({'mode':args.mode,'method':method}),flush=True)
    active_edges=edges[free[edges].any(1)]
    rl=np.linalg.norm(p[active_edges[:,0]].astype(float)-p[active_edges[:,1]],axis=1);eligible=rl>=.001
    clips={a['name']:i for i,a in enumerate(model.j['animations'])};rows=[]
    os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
    label='C' if args.mode=='harmonic' else 'B'
    for clip,time in [('Run',.2),('Run',.6),('Walk',.3),('Walk',.72)]:
        ai=clips[clip];mat=model.globals(ai,time)[model.skin['joints']]@model.ibm
        if args.mode=='thigh':
            for side in ['L','R']:
                for part in ['FrontHem','BackHem']:mat[ni[part+'.'+side]]=mat[ni['UpperLeg.'+side]]
        blended=np.einsum('vk,vkij->vij',new_weights,mat[new_joints]);linear=blended[:,:3,:3]
        pp=np.einsum('vij,vj->vi',linear,model.pos)+blended[:,:3,3]
        nn=np.einsum('vij,vj->vi',linear,model.norm);nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-15)
        actual,actualnorm=model.pose(ai,time)
        if args.mode=='harmonic':
            unchanged=np.ones(len(pp),bool);unchanged[changed_original]=False
            outside_error=float(np.max(np.abs(pp[unchanged]-actual[unchanged])))
            assert outside_error<1e-12
        else:outside_error=None
        pw=pp[representative];pl=np.linalg.norm(pw[active_edges[:,0]]-pw[active_edges[:,1]],axis=1)
        extension=pl-rl;ratio=np.divide(pl,rl,out=np.ones_like(pl),where=rl>1e-12)
        order=np.flatnonzero(eligible)[np.argsort(extension[eligible])[-8:][::-1]]
        row={'clip':clip,'time':time,'max_extension':float(extension.max()),'max_ratio_rest_edges_at_least_1mm':float(ratio[eligible].max()),'unchanged_outside_region_max_error':outside_error,
             'largest_extension_edges':[{'welded_edge':active_edges[i].tolist(),'original_rows':representative[active_edges[i]].tolist(),'rest_length':float(rl[i]),'posed_length':float(pl[i]),'ratio':float(ratio[i]),'source_positions':p[active_edges[i]].tolist(),'posed_positions':pw[active_edges[i]].tolist()} for i in order],
             'prior_witnesses':[]}
        for e in [[52858,52859],[51971,52348],[53211,53569],[51770,51773]]:
            rest=model.pos[e].astype(float);row['prior_witnesses'].append({'original_rows':e,'rest_length':float(np.linalg.norm(rest[0]-rest[1])),'actual_v05_length':float(np.linalg.norm(actual[e[0]]-actual[e[1]])),'virtual_length':float(np.linalg.norm(pp[e[0]]-pp[e[1]])),'actual_displacements':(actual[e]-rest).tolist(),'virtual_displacements':(pp[e]-rest).tolist()})
        rows.append(row)
        (OUT/f'{label}_virtual_report.json').write_text(json.dumps({'rig_sha256':EXPECTED,'role':'virtual builder experiment, not an exported rig or approval','method':method,'results':rows},indent=2)+'\n')
        print(json.dumps({'clip':clip,'time':time,'max_extension':row['max_extension'],'max_ratio':row['max_ratio_rest_edges_at_least_1mm'],'worst':row['largest_extension_edges'][0]}),flush=True)
        np.savez_compressed(OUT/f'{label}_{clip}_{time:.3f}_surface.npz',positions=pp,normals=nn,faces=model.faces)
        if clip=='Run':
            proxy=SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,pose=lambda *args:(pp,nn))
            roi=np.flatnonzero((np.abs(p[:,0])<.3)&(p[:,1]>-.16)&(p[:,1]<.16));center=(pw[roi].min(0)+pw[roi].max(0))/2
            images=[]
            for view,angle,el in [('front',0,0),('right',-90,0),('back',180,0),('under_front',-35,-32)]:
                image=OUT/f'{label}_{clip}_{time:.3f}_{view}.png';r.render(proxy,image,angle=angle,elevation=el,size=(1000,1050),center=center,span=.70,caption=f'Virtual {label} | {args.mode} field | {clip}{time:.2f} | {view}');images.append(image)
            r.sheet(images,OUT/f'{label}_{clip}_{time:.3f}_four_views.jpg',columns=2,thumb=(600,630))
    assert hashlib.sha256(path.read_bytes()).hexdigest()==EXPECTED


if __name__=='__main__':main()

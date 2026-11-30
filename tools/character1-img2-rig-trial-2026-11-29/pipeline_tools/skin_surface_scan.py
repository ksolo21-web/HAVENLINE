#!/usr/bin/env python3
"""Read-only, complete-vertex skin evaluation using pinned upstream TRS sampling.

Reports numerical observations; does not infer visual quality, support stance,
self-collision freedom, or a whole-rig approval.
"""
import argparse
from collections import defaultdict
from itertools import combinations
import math
from pathlib import Path
import numpy as np
import img2_adapter as adapter
from cuff_weight_trial import arrays, posed

r=adapter.rigmod


def scan(path, reference, out, wanted):
    rig=r.read_rig(path);ref=r.read_rig(reference)
    a=arrays(rig);b=arrays(ref)
    if not np.array_equal(a['POSITION'],b['POSITION']) or not np.array_equal(a['indices'],b['indices']):
        raise ValueError('This scanner requires source-order preserved geometry for semantic regions')
    n=len(a['POSITION']);positions=a['POSITION']; joints=a['JOINTS_0'].astype(int);weights=a['WEIGHTS_0']
    referenced=np.zeros(n,dtype=bool);referenced[a['indices']]=True
    groups=defaultdict(list)
    for i,p in enumerate(positions):
        if referenced[i]:groups[tuple(p)].append(i)
    pairs=np.asarray([p for ids in groups.values() if len(ids)>1 for p in combinations(ids,2)],dtype=int).reshape(-1,2)
    old_names=[j.node_name for j in ref.joints]
    ids=[i for i,name in enumerate(old_names) if name.startswith('BootFleece.')]
    confidence=(b['WEIGHTS_0']*np.isin(b['JOINTS_0'],ids)).sum(1)
    cuff=confidence>.5
    faces=a['indices'].reshape(-1,3)
    edges=np.unique(np.sort(np.concatenate([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]]),axis=1),axis=0)
    selected={'cuffInterior':edges[cuff[edges[:,0]]&cuff[edges[:,1]]],
              'cuffBoundary':edges[cuff[edges[:,0]]^cuff[edges[:,1]]]}
    rest_lengths={k:np.linalg.norm(positions[e[:,0]]-positions[e[:,1]],axis=1) for k,e in selected.items()}
    for k,e in selected.items():
        valid=rest_lengths[k]>1e-6; selected[k]=e[valid];rest_lengths[k]=rest_lengths[k][valid]
    footL=(positions[:,1]<.18)&(positions[:,0]>.01)&referenced
    footR=(positions[:,1]<.18)&(positions[:,0]<-.01)&referenced
    nodes=rig._document['nodes'];rest=[r._node_rest_trs(node) for node in nodes]
    report={'source':str(path),'sha256':adapter.digest(Path(path).read_bytes()),'reference':str(reference),
        'verticesPerFrame':n,'referencedSurfaceVertices':int(referenced.sum()),'unusedVerticesExcludedFromSurfaceMetrics':int((~referenced).sum()),
        'jointCount':len(rig.joints),'exactCoincidentPairs':len(pairs),
        'skinWeightMaxSumError':float(np.max(abs(weights.sum(1)-1))),
        'cuffInteriorEdges':len(selected['cuffInterior']),'cuffBoundaryEdges':len(selected['cuffBoundary']),
        'clips':[],'limitations':['No visual approval or self-intersection proof.',
            'MinY is penetration evidence, not proof of support stance or no sliding.',
            'Exact-coincident vertices can represent material seams; actual separation is recorded without claiming they must be welded.',
            'Loop velocity observations include finite-difference approximation; render review must corroborate quality.']}
    for clip in rig.clips:
        if wanted and clip.name not in wanted:continue
        times=np.linspace(0,clip.duration,math.ceil(clip.duration*120)+1)
        samplers=r._load_samplers(rig,clip)
        bound=[(ch,samplers[ch.sampler_index]) for ch in clip.channels if ch.path in r.TRS_PATHS]
        row={'name':clip.name,'duration':clip.duration,'samples':len(times),'effectiveHz':(len(times)-1)/clip.duration,
            'finiteAllVertices':True,'minimumY':float('inf'),'minimumYTime':None,
            'maxCoincidentSeparation':0.,'maxCoincidentSeparationTime':None,
            'maxCoincidentPair':None,'maxFrameP95CoincidentSeparation':0.,
            'strain':{k:{'minRatio':float('inf'),'maxRatio':0.,'maxFrameP95AbsoluteStrain':0.,
                        'maxAbsoluteLengthChangeMetres':0.,'worstRatioEdge':None,'worstRatioRestLengthMetres':None,
                        'worstRatioDeformedLengthMetres':None,'worstRatioTime':None} for k in selected},
            'frames':[]}
        first=second=previous=previous_velocity=None;max_velocity_change=0.
        for step,t in enumerate(times):
            world,_=r._pose_at(rig,nodes,rest,bound,float(t),clip.name)
            v=posed(rig,world,positions,joints,weights)
            if not np.isfinite(v).all():row['finiteAllVertices']=False;raise ValueError('Nonfinite skinned output')
            minY=float(v[referenced,1].min())
            if minY<row['minimumY']:row['minimumY']=minY;row['minimumYTime']=float(t)
            gaps=np.linalg.norm(v[pairs[:,0]]-v[pairs[:,1]],axis=1)
            worst=int(np.argmax(gaps));maximum=float(gaps[worst])
            if maximum>row['maxCoincidentSeparation']:
                row['maxCoincidentSeparation']=maximum;row['maxCoincidentSeparationTime']=float(t)
                row['maxCoincidentPair']=pairs[worst].tolist()
            row['maxFrameP95CoincidentSeparation']=max(row['maxFrameP95CoincidentSeparation'],float(np.quantile(gaps,.95)))
            for key,e in selected.items():
                lengths=np.linalg.norm(v[e[:,0]]-v[e[:,1]],axis=1)
                ratios=lengths/rest_lengths[key];s=row['strain'][key]
                s['minRatio']=min(s['minRatio'],float(ratios.min()))
                worst_ratio=int(np.argmax(ratios))
                if ratios[worst_ratio]>s['maxRatio']:
                    s['maxRatio']=float(ratios[worst_ratio]);s['worstRatioEdge']=e[worst_ratio].tolist()
                    s['worstRatioRestLengthMetres']=float(rest_lengths[key][worst_ratio])
                    s['worstRatioDeformedLengthMetres']=float(lengths[worst_ratio]);s['worstRatioTime']=float(t)
                s['maxAbsoluteLengthChangeMetres']=max(s['maxAbsoluteLengthChangeMetres'],float(abs(lengths-rest_lengths[key]).max()))
                s['maxFrameP95AbsoluteStrain']=max(s['maxFrameP95AbsoluteStrain'],float(np.quantile(abs(ratios-1),.95)))
            row['frames'].append({'t':float(t),'minY':minY,'leftFootRegionMinY':float(v[footL,1].min()),
                                  'rightFootRegionMinY':float(v[footR,1].min()),'maxCoincidentSeparation':maximum})
            if step==0:first=v.copy()
            if step==1:second=v.copy()
            if previous is not None:
                velocity=(v-previous)/(times[step]-times[step-1])
                if previous_velocity is not None:max_velocity_change=max(max_velocity_change,float(np.linalg.norm(velocity-previous_velocity,axis=1).max()))
                previous_velocity=velocity
            previous=v
        start_velocity=(second-first)/(times[1]-times[0])
        jump=np.linalg.norm(start_velocity-previous_velocity,axis=1)
        row['loop']={'maxVertexEndpointDistance':float(np.linalg.norm(previous-first,axis=1).max()),
            'seamVelocityJumpMaxMps':float(jump.max()),'seamVelocityJumpP95Mps':float(np.quantile(jump,.95)),
            'maxIntraClipAdjacentVelocityChangeMps':max_velocity_change}
        report['clips'].append(row)
    adapter.save(out,report)
    print({**{k:v for k,v in report.items() if k!='clips'},'clips':[{k:v for k,v in row.items() if k!='frames'} for row in report['clips']]})


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('candidate',type=Path);p.add_argument('reference',type=Path)
    p.add_argument('--out',type=Path,required=True);p.add_argument('--clips',nargs='*')
    a=p.parse_args();scan(a.candidate,a.reference,a.out,a.clips)

#!/usr/bin/env python3
"""Compare actual candidate channels and same-time skinned surfaces with source."""
import argparse
import math
from pathlib import Path
import numpy as np
import img2_adapter as adapter
from cuff_weight_trial import arrays, posed

r=adapter.rigmod


def channel_fingerprints(rig, clip):
    animation=rig._document['animations'][clip.animation_index]
    result={}
    for channel in animation['channels']:
        sampler=animation['samplers'][channel['sampler']]
        node=channel['target']['node'];path=channel['target']['path']
        result[(node,path)]={'node':node,'name':rig._document['nodes'][node].get('name'), 'path':path,
            'interpolation':sampler.get('interpolation','LINEAR'),
            'inputSha256':adapter.digest(adapter.packed_accessor(rig._document,rig._bin,sampler['input'])),
            'outputSha256':adapter.digest(adapter.packed_accessor(rig._document,rig._bin,sampler['output'])),
            'inputFormat':{k:rig._document['accessors'][sampler['input']].get(k) for k in ['componentType','type','count','normalized']},
            'outputFormat':{k:rig._document['accessors'][sampler['output']].get(k) for k in ['componentType','type','count','normalized']}}
    return result


def scan(candidate, source, out):
    src=r.read_rig(source);dst=r.read_rig(candidate);sa=arrays(src);da=arrays(dst)
    if not np.array_equal(sa['POSITION'],da['POSITION']):raise ValueError('Surface comparison requires original positions/order')
    ref_pr=src._document['meshes'][0]['primitives'][0];dst_pr=dst._document['meshes'][0]['primitives'][0]
    exact_weights={k:adapter.packed_accessor(src._document,src._bin,ref_pr['attributes'][k])==adapter.packed_accessor(dst._document,dst._bin,dst_pr['attributes'][k]) for k in ['JOINTS_0','WEIGHTS_0']}
    report={'sourceSha256':adapter.digest(Path(source).read_bytes()),'candidateSha256':adapter.digest(Path(candidate).read_bytes()),
        'nodeGraphAndRestTransformsExactlyEqual':src._document['nodes']==dst._document['nodes'],
        'skinJointOrderExactlyEqual':[j.node_index for j in src.joints]==[j.node_index for j in dst.joints],
        'inverseBindMatricesExactlyEqual':src.inverse_bind_matrices==dst.inverse_bind_matrices,
        'jointAndWeightAccessorBytesExactlyEqual':exact_weights,
        'comparisonFrame':'Identical clip times in seconds; same original vertex indices and mesh coordinate frame',
        'lowerRegionDefinition':'All original vertices with rest Y < 0.55 metres, including unreferenced vertices',
        'clips':[]}
    lower=sa['POSITION'][:,1]<.55
    for clip in dst.clips:
        old=next(c for c in src.clips if c.name==clip.name)
        a,b=channel_fingerprints(src,old),channel_fingerprints(dst,clip)
        keys=sorted(set(a)|set(b));ledger=[]
        for key in keys:
            before,after=a.get(key),b.get(key)
            same=before==after
            ledger.append({'node':key[0],'name':src._document['nodes'][key[0]].get('name'),'path':key[1],
                'byteExact':same,'timingBytesExact':before and after and before['inputSha256']==after['inputSha256'],
                'before':before,'after':after})
        row={'name':clip.name,'sameDuration':old.duration==clip.duration,'sourceChannelCount':len(a),
            'candidateChannelCount':len(b),'byteExactChannels':sum(x['byteExact'] for x in ledger),
            'changedChannels':[{k:v for k,v in x.items() if k not in ['before','after']} for x in ledger if not x['byteExact']],
            'channelLedger':ledger,'lowerVertices':int(lower.sum()),'maxLowerSurfaceDeltaMetres':0.,
            'lowerSurfaceExactlyEqualAllSamples':True,'maxWholeSurfaceDeltaMetres':0.,'changedSurfaceVertexCount':0}
        prepared=[]
        for rig,c,data in [(src,old,sa),(dst,clip,da)]:
            nodes=rig._document['nodes'];rest=[r._node_rest_trs(n) for n in nodes];samplers=r._load_samplers(rig,c)
            bound=[(ch,samplers[ch.sampler_index]) for ch in c.channels if ch.path in r.TRS_PATHS]
            prepared.append((rig,c,data,nodes,rest,bound))
        times=np.linspace(0,clip.duration,math.ceil(clip.duration*120)+1);ever=np.zeros(len(lower),bool)
        for t in times:
            surfaces=[]
            for rig,c,data,nodes,rest,bound in prepared:
                world,_=r._pose_at(rig,nodes,rest,bound,float(t),c.name)
                surfaces.append(posed(rig,world,data['POSITION'],data['JOINTS_0'].astype(int),data['WEIGHTS_0']))
            delta=np.linalg.norm(surfaces[0]-surfaces[1],axis=1)
            row['lowerSurfaceExactlyEqualAllSamples'] &= bool(np.array_equal(surfaces[0][lower],surfaces[1][lower]))
            row['maxLowerSurfaceDeltaMetres']=max(row['maxLowerSurfaceDeltaMetres'],float(delta[lower].max()))
            if delta.max()>row['maxWholeSurfaceDeltaMetres']:
                row['maxWholeSurfaceDeltaMetres']=float(delta.max());row['maxWholeDeltaTime']=float(t);row['maxWholeDeltaVertex']=int(delta.argmax())
            ever|=delta>1e-9
        row['changedSurfaceVertexCount']=int(ever.sum());row['samples']=len(times)
        report['clips'].append(row)
    adapter.save(out,report)
    print({**{k:v for k,v in report.items() if k!='clips'},'clips':[{k:v for k,v in c.items() if k!='channelLedger'} for c in report['clips']]})


if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('candidate',type=Path);p.add_argument('source',type=Path);p.add_argument('--out',type=Path,required=True)
    a=p.parse_args();scan(a.candidate,a.source,a.out)

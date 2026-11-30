#!/usr/bin/env python3
"""Read-only frozen v05 garment-return and hand-support diagnostics."""
import hashlib
import json
import os
from pathlib import Path
import sys
from types import SimpleNamespace
import numpy as np
from PIL import Image

OUT=Path(__file__).resolve().parent
ROOT=OUT.parents[2]
SKILL=Path('/home/agent/.codex/skills/remote-skills/skill-6a9d730d8f088191adfd4c13f733409d/scripts')
sys.path.insert(0,str(SKILL))
import render_glb as r
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
RIG=ROOT/'local_rig/character1-slender-rig-v05.glb'
EXPECTED='52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'


def main():
    assert hashlib.sha256(RIG.read_bytes()).hexdigest()==EXPECTED
    model=r.GLB(RIG);bind=np.load(ROOT/'local_rig/repaired_rig_v03_correctives/bind_mesh.npz')
    p=bind['positions'];tri=bind['triangles'];mapping=bind['original_to_unique'];ref=bind['referenced_original']
    representative=np.full(len(p),len(mapping),np.int64);np.minimum.at(representative,mapping[ref],ref)
    assert np.array_equal(model.pos[representative],p)
    masks=np.load(ROOT/'evidence/garment_fit/garment-mask-v01.npz');control=masks['control_weight']
    source_context=json.loads((ROOT/'evidence/garment_fit/return-edge-witnesses.json').read_text())
    edges=np.unique(np.sort(np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]]),axis=1),axis=0)
    active_edges=edges[(control[edges]>0).any(1)]
    rest_length=np.linalg.norm(p[active_edges[:,0]].astype(float)-p[active_edges[:,1]],axis=1)
    clips={a['name']:i for i,a in enumerate(model.j['animations'])}
    report={'rig_sha256':EXPECTED,'role':'builder diagnostic, not independent approval','poses':[],
            'method':'Actual GLB pose evaluation, exact source edge lengths, full mesh textured camera captures.',
            'scope':'Edges touching a nonzero frozen garment mask at four requested gait phases; no whole-cycle collision claim.'}
    roi=np.flatnonzero((np.abs(p[:,0])<.30)&(p[:,1]>-.16)&(p[:,1]<.16)&(np.abs(p[:,2])<.25))
    for clip,time in [('Run',.2),('Run',.6),('Walk',.3),('Walk',.72)]:
        posed,normals=model.pose(clips[clip],time);pw=posed[representative]
        length=np.linalg.norm(pw[active_edges[:,0]]-pw[active_edges[:,1]],axis=1)
        extension=length-rest_length;ratio=np.divide(length,rest_length,out=np.ones_like(length),where=rest_length>1e-12)
        eligible=rest_length>=.001
        order=np.flatnonzero(eligible)[np.argsort(extension[eligible])[-10:][::-1]]
        row={'clip':clip,'time':time,'edges_tested':len(active_edges),'max_extension':float(extension.max()),
             'max_ratio_for_rest_edges_at_least_1mm':float(ratio[eligible].max()),
             'largest_extension_edges':[{'welded_edge':active_edges[i].tolist(),'original_rows':representative[active_edges[i]].tolist(),
                 'rest_length':float(rest_length[i]),'posed_length':float(length[i]),'extension':float(extension[i]),
                 'ratio':float(ratio[i]),'source_positions':p[active_edges[i]].tolist(),'posed_positions':pw[active_edges[i]].tolist(),
                 'mask':control[active_edges[i]].tolist()} for i in order],
             'return_witnesses':[]}
        for witness in source_context['edges']:
            e=np.array(witness['welded_edge']);rl=float(np.linalg.norm(p[e[0]].astype(float)-p[e[1]]));pl=float(np.linalg.norm(pw[e[0]]-pw[e[1]]))
            row['return_witnesses'].append({'welded_edge':e.tolist(),'original_rows':witness['original_rows'],
                'rest_length':rl,'posed_length':pl,'ratio':pl/rl,'extension':pl-rl,'posed_positions':pw[e].tolist()})
        report['poses'].append(row)
        (OUT/'return-strain.json').write_text(json.dumps(report,indent=2)+'\n')
        print(json.dumps({'clip':clip,'time':time,'max_extension':row['max_extension'],
                          'max_ratio_rest_edge_above_1mm':row['max_ratio_for_rest_edges_at_least_1mm'],
                          'worst':row['largest_extension_edges'][0]}),flush=True)
        proxy=SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,pose=lambda *args:(posed,normals))
        center=(pw[roi].min(0)+pw[roi].max(0))/2
        images=[]
        for view,angle,elev in [('front',0,0),('right',-90,0),('back',180,0),('under_front',-35,-32)]:
            path=OUT/f'{clip}_{time:.3f}_{view}.png'
            r.render(proxy,path,angle=angle,elevation=elev,size=(1000,1050),center=center,span=.70,
                     caption=f'v05 {clip} {time:.3f}s | actual coat | {view}')
            images.append(path)
        r.sheet(images,OUT/f'{clip}_{time:.3f}_four_views.jpg',columns=2,thumb=(600,630))
    # A tightly bounded former hand-wall witness: actual new baked bytes.
    ai=clips['FingerProbe'];rest,_=model.pose(ai,0);posed,_=model.pose(ai,1.7)
    rows=np.unique(model.faces[[184404,184499]])
    hand={'clip':'FingerProbe','time':1.7,'faces':[184404,184499],'original_rows':rows.tolist(),
          'max_actual_vertex_displacement_from_rest':float(np.linalg.norm(posed[rows]-rest[rows],axis=1).max()),
          'limit':'Specific former Middle-wall witness only; no general hand clearance pass.'}
    (OUT/'hand-cap-targeted-retest.json').write_text(json.dumps({'rig_sha256':EXPECTED,**hand},indent=2)+'\n')
    assert hashlib.sha256(RIG.read_bytes()).hexdigest()==EXPECTED
    print(json.dumps({'hand_cap_retest':hand,'rig_unchanged':True}),flush=True)


if __name__=='__main__':main()

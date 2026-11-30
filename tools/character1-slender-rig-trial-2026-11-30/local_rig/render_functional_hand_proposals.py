#!/usr/bin/env python3
"""Actual textured multiviews of frozen virtual grip and Index helper poses."""
from pathlib import Path
import json
import os
import numpy as np
from fit_thumb_motion import ROOT,GLB,sha
import render_glb as renderer


def main():
    base=ROOT/'evidence/rig_v05/functional_thumb_opposition'
    out=base/'functional_proposal_views';out.mkdir(exist_ok=True)
    if(out/'manifest.json').exists():raise FileExistsError(out/'manifest.json')
    os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';model=GLB(candidate)
    captures=[];groups={}
    cases=[('Index_before','L',base/'left_index_dip_volume/cmc5_baseline.npz'),
           ('Index_midpoint','L',base/'index_dip_sampled_support/samples_3/functional_index_endpoint.npz'),
           ('Grip_contact','L',base/'relaxed_fist_exposed_surface/both_hands_virtual_endpoint.npz'),
           ('Grip_contact','R',base/'relaxed_fist_exposed_surface/both_hands_virtual_endpoint.npz')]
    for case,side,archive in cases:
        with np.load(archive)as z:p,n=z['positions'].copy(),z['normals'].copy()
        model.pose=lambda *args,p=p,n=n:(p,n);sign=1 if side=='L'else-1
        center=np.array([sign*.744,.412,-.025]);paths=[]
        for view,angle,elevation in [('palmar',0,-65),('web_oblique',sign*35,-20),('edge',0,0)]:
            path=out/f'{case}_{side}_{view}.png'
            renderer.render(model,path,angle=angle,elevation=elevation,center=center,span=.225,size=(1000,1000),caption=f'{case} / {side} / {view} / virtual proposal')
            paths.append(path);captures.append({'case':case,'side':side,'view':view,'path':str(path.relative_to(ROOT)),
                'sha256':sha(path),'poseArchive':str(archive.relative_to(ROOT)),'poseSha256':sha(archive),
                'angle':angle,'elevation':elevation,'centerM':center.tolist(),'spanM':.225})
        groups[(case,side)]=paths
        renderer.sheet(paths,out/f'{case}_{side}_multiview.jpg',columns=3,thumb=(700,700))
    renderer.sheet(groups[('Index_before','L')]+groups[('Index_midpoint','L')],out/'Index_midpoint_comparison.jpg',columns=3,thumb=(700,700))
    manifest={'status':'ACTUAL_FROZEN_PROPOSAL_CAPTURES_PENDING_INDEPENDENT_REVIEW','candidateSha256':sha(candidate),
        'codeSha256':sha(__file__),'rendererSha256':sha(Path(renderer.__file__)),'captures':captures,
        'scope':'Virtual diagnostic poses with original geometry/materials, rendered from exact stored float64 arrays. No PBR or whole-rig approval. All measured local cap events are retained in numeric reports.'}
    (out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n');print(out/'manifest.json',flush=True)


if __name__=='__main__':main()

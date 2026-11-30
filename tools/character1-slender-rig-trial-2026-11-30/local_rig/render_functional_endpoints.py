#!/usr/bin/env python3
"""Render exact saved coherent endpoint arrays, including failed Little fits."""
import json
import os
from pathlib import Path
import numpy as np
from fit_thumb_motion import ROOT,GLB,sha
import render_glb as renderer


def main():
    root=ROOT/'evidence/rig_v05/functional_thumb_opposition/endpoints_v02'
    out=root/'views';out.mkdir(exist_ok=True)
    if(out/'manifest.json').exists():raise FileExistsError(out/'manifest.json')
    os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
    model=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb')
    rows=[]
    for side,sign in [('L',1),('R',-1)]:
        for target in ['index','little']:
            archive=root/f'{side}_{target}/virtual_endpoint.npz'
            with np.load(archive)as data:p,n=data['positions'].copy(),data['normals'].copy()
            model.pose=lambda *args,p=p,n=n:(p,n)
            center=np.array([sign*.744,.412,-.025]);images=[]
            for view,angle,elevation in [('palmar',0,-65),('web_oblique',sign*35,-20),('edge',0,0)]:
                path=out/f'{side}_{target}_{view}.png'
                renderer.render(model,path,angle=angle,elevation=elevation,center=center,span=.225,size=(1000,1000),
                    caption=f'{side} {target} | coherent endpoint v02 | {view} | NOT APPROVED')
                images.append(path)
                rows.append({'side':side,'target':target,'view':view,'path':str(path.relative_to(ROOT)),
                    'sha256':sha(path),'archive':str(archive.relative_to(ROOT)),'archiveSha256':sha(archive),
                    'angle':angle,'elevation':elevation,'centerM':center.tolist(),'spanM':.225})
            renderer.sheet(images,out/f'{side}_{target}_multiview.jpg',columns=3,thumb=(700,700))
    manifest={'status':'ACTUAL_SAVED_VIRTUAL_POSES_NOT_APPROVED','candidateSha256':sha(model.path),
        'codeSha256':sha(__file__),'rendererSha256':sha(Path(renderer.__file__)),'views':rows,
        'interpretation':'Index pad geometry goal passes but surface crossings remain. Little pad goals fail. Actual textured full-mesh raster, not a PBR certification.'}
    (out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')


if __name__=='__main__':main()

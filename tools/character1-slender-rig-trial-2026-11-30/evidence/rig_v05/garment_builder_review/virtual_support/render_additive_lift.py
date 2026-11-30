#!/usr/bin/env python3
"""Actual textured triangle views of frozen additive15mm proposals."""
from pathlib import Path
import os
import sys
from types import SimpleNamespace
import numpy as np
from scan_virtual_c_walk import ROOT,HERE,GLB,sha,RIG_HASH
import render_glb as renderer

os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
model=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb')
assert sha(model.path)==RIG_HASH
referenced=np.unique(model.faces)
roi=referenced[(np.abs(model.pos[referenced,0])<.3)&(model.pos[referenced,1]>-.16)&(model.pos[referenced,1]<.16)]
for sample in [.2,.6]:
    folder=HERE/f'additive_lift/D15_Run_{sample:.3f}'
    data=np.load(folder/'surface.npz');positions=data['positions'];normals=data['normals']
    assert np.array_equal(data['faces'],model.faces)
    proxy=SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,
                          pose=lambda *args:(positions,normals))
    center=(positions[roi].min(0)+positions[roi].max(0))/2
    images=[]
    for view,angle,elevation in [('front',0,0),('right',-90,0),('back',180,0),('under_front',-35,-32)]:
        path=folder/f'{view}.png'
        renderer.render(proxy,path,angle=angle,elevation=elevation,size=(1000,1050),
                        center=center,span=.70,
                        caption=f'Virtual C +15mm lift | Run {sample:.2f} | {view} | NOT APPROVED')
        images.append(path)
    renderer.sheet(images,folder/'four-views.jpg',columns=2,thumb=(600,630))
    print(str(folder/'four-views.jpg'),flush=True)

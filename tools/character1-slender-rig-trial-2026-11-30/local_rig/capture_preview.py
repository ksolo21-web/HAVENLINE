#!/usr/bin/env python3
"""Actual exported mesh preview sheets; not a substitute for full-cycle review."""
import hashlib,json,os,sys
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,'/home/agent/.codex/skills/remote-skills/skill-6a9d730d8f088191adfd4c13f733409d/scripts')
import render_glb as r
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
source=Path(sys.argv[1]);out=Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True);m=r.GLB(source);names={a['name']:i for i,a in enumerate(m.j['animations'])};records=[]
def shot(label,ai,t,angle,el,center,span,size):
    p=out/(label+'.jpg');r.render(m,p,animation=ai,time=t,angle=angle,elevation=el,center=np.array(center) if center is not None else None,span=span,size=size,caption=label.replace('_',' '));records.append({'file':p.name,'clip':m.j['animations'][ai]['name'],'time':t,'angle':angle,'elevation':el});return p
body=[]
for name in ['Walk','Run']:
    ai=names[name]
    for angle in [0,90,145]:
        for phase in [0,.25,.5,.75]:body.append(shot(f'{name}_view{angle}_phase{phase}',ai,m.duration(ai)*phase,angle,3,None,2.25,(650,760)))
r.sheet(body,out/'body-review.jpg',columns=4,thumb=(325,380))
for s,sg in [('L',1),('R',-1)]:
    hand=[]
    for label,t in [('partial',.9),('grip',2.7),('spread',4.4),('thumb_opposition',6.85)]:
        for view,angle,el in [('palm',0,-80),('back',0,80),('edge',0,0)]:hand.append(shot(s+'_'+label+'_'+view,names['HandRanges'],t,angle,el,[sg*.755,.43,0],.35,(800,800)))
    r.sheet(hand,out/(s+'_hand-review.jpg'),columns=3,thumb=(400,400))
(out/'manifest.json').write_text(json.dumps({'candidate_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'status':'BUILDER_STATIC_PHASE_PREVIEW_NOT_APPROVAL','images':records},indent=2)+'\n');print(json.dumps({'images':len(records),'out':str(out)}))

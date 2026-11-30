#!/usr/bin/env python3
"""Actual textured-triangle identity views; not a PBR or rig approval render."""
import hashlib
import json
import os
from pathlib import Path
import sys
import numpy as np

ROOT=Path(__file__).resolve().parent.parent
SCRIPT=Path('/home/agent/.codex/skills/remote-skills/skill-6a9d730d8f088191adfd4c13f733409d/scripts')
sys.path.insert(0,str(SCRIPT))
import render_glb as r
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')


def digest(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main():
    cases=[('candidate_a','01a011c7-d13a-74a3-aff4-45e8890012d9','a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634',.80,.44),('candidate_b','01a011c6-d9b7-7e97-b4d2-0ff0efe7a5eb','8edcf7d234333320fcfbde985d25c5f2169b9912f384ad4a3d81fce2646e0743',.84,.33)]
    summary=[]
    for name,task,expected,hand_x,hand_y in cases:
        source=ROOT/'source'/(task+'.glb');assert digest(source)==expected
        m=r.GLB(source);p,_=m.pose();lo,hi=p.min(0),p.max(0);center=(lo+hi)/2
        out=ROOT/'previews'/name/'cpu_identity';out.mkdir(parents=True,exist_ok=True)
        caption=name.replace('_',' ').upper();views=[]
        def capture(title,angle,elevation=0,point=None,span=None,size=(1000,1100)):
            path=out/(title+'.png')
            r.render(m,path,angle=angle,elevation=elevation,size=size,caption=caption+' | '+title.replace('_',' '),center=center if point is None else np.array(point),span=span)
            views.append({'name':title,'path':str(path),'sha256':digest(path),'angle':angle,'elevation':elevation,'center':(center if point is None else np.array(point)).tolist(),'vertical_span':span})
            print(json.dumps({'candidate':name,'rendered':title,'path':str(path)}),flush=True)
        full_span=max(hi[1]-lo[1],(hi[0]-lo[0])*1.035)*1.15
        capture('front',0,span=full_span)
        capture('front_three_quarter',35,span=full_span)
        for sign,label in [(1,'posx'),(-1,'negx')]:
            point=[sign*hand_x,hand_y,-.015]
            capture('hand_'+label+'_top',0,elevation=85,point=point,span=.32,size=(1000,1000))
            capture('hand_'+label+'_bottom',0,elevation=-85,point=point,span=.32,size=(1000,1000))
            capture('hand_'+label+'_edge',0,elevation=0,point=point,span=.32,size=(1000,1000))
        capture('knees_front',0,point=[0,-.40,0],span=.70,size=(1000,1000))
        capture('knee_side',90,point=[.14,-.40,0],span=.70,size=(1000,1000))
        for title,angle in [('back',180),('right',90),('left',-90),('rear_three_quarter',145)]:capture(title,angle,span=full_span)
        record={'source_path':str(source),'sha256':expected,'render_method':'CPU raster of actual textured triangles and normals; no PBR certification or anatomy/rig approval implied.','neutral_pose':True,'crop_landmarks':'Hand region centers selected from actual source vertex bounds and initial Blender front renders; knee centers from observed leg/pad location.','hand_side_labels':'posx/negx identify source X side, not an unverified anatomical handedness assertion.','views':views,'source_unchanged':digest(source)==expected}
        (out/'render-manifest.json').write_text(json.dumps(record,indent=2)+'\n');summary.append(record)
    (ROOT/'source_identity/source-render-summary.json').write_text(json.dumps(summary,indent=2)+'\n')
    for title,images in [
        ('source-body-comparison',[ROOT/'previews'/n/'cpu_identity'/(view+'.png') for view in ['front','front_three_quarter'] for n,_,_,_,_ in cases]),
        ('source-hand-comparison',[ROOT/'previews'/n/'cpu_identity'/(view+'.png') for view in ['hand_posx_top','hand_posx_bottom','hand_negx_top','hand_negx_bottom'] for n,_,_,_,_ in cases]),
        ('source-knee-comparison',[ROOT/'previews'/n/'cpu_identity'/(view+'.png') for view in ['knees_front','knee_side'] for n,_,_,_,_ in cases])]:
        r.sheet(images,ROOT/'previews'/(title+'.jpg'),columns=2,thumb=(600,660 if title=='source-body-comparison' else 600))


if __name__=='__main__':main()

#!/usr/bin/env python3
"""Actual textured before/after captures and static slot-separation checks."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import sys
from types import SimpleNamespace
import numpy as np

ROOT=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(ROOT/'pipeline_tools'))
from fit_source_anatomy import SourceGLB,Surface,TASK,EXPECTED
SKILL=Path('/home/agent/.codex/skills/remote-skills/skill-6a9d730d8f088191adfd4c13f733409d/scripts')
sys.path.insert(0,str(SKILL));import render_glb as renderer
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')


def digest(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def geometry(path):
    g=SourceGLB(path);p=g.j['meshes'][0]['primitives'][0];v=g.acc(p['attributes']['POSITION']).astype(float);f=g.acc(p['indices']).reshape(-1,3).astype(int)
    return SimpleNamespace(vertices=v,faces=f,triangles=v[f])


def main():
    ap=argparse.ArgumentParser();ap.add_argument('--candidate',type=Path,default=ROOT/'local_rig/hand_repair_candidate_v01.glb');ap.add_argument('--out',type=Path,default=ROOT/'evidence/hand_repair');ap.add_argument('--scope',type=Path,default=ROOT/'local_rig/hand_repair_scope.json');args=ap.parse_args()
    source=ROOT/'source'/(TASK+'.glb');candidate=args.candidate.resolve();out=args.out.resolve();out.mkdir(parents=True,exist_ok=True)
    assert digest(source)==EXPECTED
    models=[('source',renderer.GLB(source)),('repaired',renderer.GLB(candidate))]
    files=[]
    for side,sign in [('L',1),('R',-1)]:
        selected=[]
        for view,elevation in [('dorsal',85),('palmar',-85),('edge',0)]:
            for label,model in models:
                path=out/f'{side}_{view}_{label}.png'
                renderer.render(model,path,angle=0,elevation=elevation,size=(1300,1200),center=np.array([sign*.765,.44,-.015]),span=.29,caption=f'A {side} hand | {label} | {view} | actual mesh')
                files.append(path);selected.append(path)
        renderer.sheet(selected,out/f'{side}_before_after.jpg',columns=2,thumb=(650,600))
    full=[]
    for label,model in models:
        path=out/f'full_front_{label}.png';renderer.render(model,path,angle=0,elevation=0,size=(1000,1100),center=np.array([-.00061199,-.00109151,-.000819]),span=2.2,caption=f'Source A | {label} | actual mesh');files.append(path);full.append(path)
    renderer.sheet(full,out/'full_front_before_after.jpg',columns=2,thumb=(600,660))
    shapes=[('source',geometry(source)),('repaired',geometry(candidate))];sections=[]
    for side,sign in [('L',1),('R',-1)]:
        for station in [.76,.77,.79,.805,.83,.845]:
            row={'side':side,'outward_x':station}
            for label,shape in shapes:
                contours=[s for s in Surface.section(shape,0,sign*station) if .35<s['center'][1]<.52 and s['center'][2]<.04]
                row[label+'_finger_contours']=len(contours)
            sections.append(row)
    scope=json.loads(args.scope.read_text());rays=[]
    for slot in scope['slots']:
        q=np.array(slot['rounded_root_center_xz']);direction=np.array(slot['axis_xz']);sign=1 if slot['name'].startswith('L') else -1
        station=.79;t=(station*sign-q[0])/direction[0];point2=q+direction*t;point=[point2[0],.45,point2[1]]
        row={'slot':slot['name'],'query_line_xz':point2.tolist()}
        for label,shape in shapes:row[label+'_surface_intersections']=[h for h in Surface.ray(shape,point,1) if .35<h['position'][1]<.52]
        rays.append(row)
    report={'source_sha256':digest(source),'candidate_sha256':digest(candidate),'candidate_path':str(candidate.relative_to(ROOT)),'status':'STATIC_REVIEW_EVIDENCE_READY; no skin or motion approval','actual_renders':[{'path':str(p.relative_to(ROOT)),'sha256':digest(p)} for p in files],'sections':sections,'slot_centerline_ray_tests':rays,'expected_result':'Four separate finger contours before the shortest fingertip; no surface intersections along each slot centerline through the glove. All checks are static.','source_unchanged':digest(source)==EXPECTED}
    (out/'static-review.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({'candidate_sha256':report['candidate_sha256'],'images':len(files),'sections':sections,'slot_void_checks':[{k:v for k,v in r.items() if not k.endswith('_intersections')}|{'source_hits':len(r['source_surface_intersections']),'repaired_hits':len(r['repaired_surface_intersections'])} for r in rays]}),flush=True)


if __name__=='__main__':main()

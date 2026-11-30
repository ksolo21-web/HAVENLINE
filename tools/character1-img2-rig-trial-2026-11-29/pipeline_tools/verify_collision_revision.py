#!/usr/bin/env python3
"""Verify a collision repair's exact source witness parity and reused Run."""
import importlib.util
import json
from pathlib import Path
import sys
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
import full_surface_delta_scan as scan

ROOT=scan.ROOT
spec=importlib.util.spec_from_file_location('rig_cpu',scan.RENDERER)
mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
source=mod.GLB(ROOT/'source_assets/repo_Character1Fresh.glb')
prior=mod.GLB(ROOT/'meshy_output/havenline-character-copy/adapted_candidate_v2/Havenline-Character1-Img2-Adapted-Copy-v2.glb')
candidate=mod.GLB(ROOT/'meshy_output/havenline-character-copy/adapted_candidate_v3/Havenline-Character1-Img2-Adapted-Copy-v3.glb')
assert scan.digest(candidate.path)=='a71a6e56cb86905a9579c4e96b6d32ccaddc0a78497f391b62b637d250cbed95'
assert scan.digest(prior.path)=='6b670afe1ce683abc84c7dd5aa47bba27773b761f45ee32168451b9c8e01a502'
assert source.j['nodes']==prior.j['nodes']==candidate.j['nodes']
for attr in ['pos','faces','joints','weights','ibm']:
    assert np.array_equal(getattr(prior,attr),getattr(candidate,attr))
def clip_index(model,name):return next(i for i,a in enumerate(model.j['animations']) if a.get('name')==name)
def channels(model,name):
    animation=model.j['animations'][clip_index(model,name)]
    result={}
    for ch in animation['channels']:
        sampler=animation['samplers'][ch['sampler']]
        target=ch['target']
        key=(model.j['nodes'][target['node']]['name'],target['path'])
        result[key]=(sampler.get('interpolation','LINEAR'),model.acc(sampler['input']).tobytes(),model.acc(sampler['output']).tobytes())
    return result
assert channels(prior,'Run')==channels(candidate,'Run')
pc,cc=channels(prior,'Walk'),channels(candidate,'Walk')
changed=[list(k) for k in pc if pc[k]!=cc[k]]
assert changed==[['Forearm.R','rotation']],changed
assert cc[('Forearm.R','rotation')]==channels(source,'Walk')[('Forearm.R','rotation')]
prior_events=json.loads(Path('/tmp/havenline-rig-current-evidence/full_surface_v2/quick_regions/physical-region-events.json').read_text())
groups={}
for event in prior_events:
    if event['clip']=='Walk' and event['side']=='R':
        groups.setdefault(event['time_seconds'],set()).update([event['face_a'],event['face_b']])
cases=[]
for t,faces in groups.items():
    vertices=np.unique(source.faces[sorted(faces)])
    a=source.pose(clip_index(source,'Walk'),t)[0][vertices]
    b=candidate.pose(clip_index(candidate,'Walk'),t)[0][vertices]
    cases.append({'time_seconds':t,'faces':sorted(faces),'vertex_count':len(vertices),'positions_exactly_equal_source':bool(np.array_equal(a,b)),'max_delta_m':float(np.linalg.norm(a-b,axis=1).max())})
out=Path('/tmp/havenline-rig-current-evidence/full_surface_v3');out.mkdir(parents=True,exist_ok=True)
report={'prior_sha256':scan.digest(prior.path),'candidate_sha256':scan.digest(candidate.path),'run_all_channel_arrays_and_interpolations_exactly_unchanged':True,'run_same_nodes_skin_geometry':True,'walk_changed_since_v2':changed,'walk_forearm_right_exact_source_channel':True,'all_prior_right_walk_crossing_surface_witnesses':cases,'reuse_run_region_result':'v2 Run nine phases per side valid for v3 because every relevant input byte and node transform is unchanged'}
scan.write_json(out/'revision-equivalence.json',report)
print(json.dumps(report),flush=True)

#!/usr/bin/env python3
"""Read-only exact V3-to-V4 right-forearm repair and Walk reuse proof."""
import importlib.util
import json
from pathlib import Path
import sys
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
import full_surface_delta_scan as scan

spec=importlib.util.spec_from_file_location('rig_cpu',scan.RENDERER)
mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
source=mod.GLB(scan.ROOT/'source_assets/repo_Character1Fresh.glb')
prior=mod.GLB(scan.ROOT/'meshy_output/havenline-character-copy/adapted_candidate_v3/Havenline-Character1-Img2-Adapted-Copy-v3.glb')
candidate=mod.GLB(scan.ROOT/'meshy_output/havenline-character-copy/adapted_candidate_v4/Havenline-Character1-Img2-Adapted-Copy-v4.glb')
assert scan.digest(prior.path)=='a71a6e56cb86905a9579c4e96b6d32ccaddc0a78497f391b62b637d250cbed95'
assert scan.digest(candidate.path)=='0a164a31f353e4b249e9084e27100fb76e200b3a81396c9dd4c01f4c864d6f75'
assert source.j['nodes']==prior.j['nodes']==candidate.j['nodes']
for attr in ['pos','faces','joints','weights','ibm']:
    assert np.array_equal(getattr(prior,attr),getattr(candidate,attr))
def ai(model,name):return next(i for i,a in enumerate(model.j['animations']) if a.get('name')==name)
def channels(model,name):
    animation=model.j['animations'][ai(model,name)];result={}
    for ch in animation['channels']:
        sampler=animation['samplers'][ch['sampler']];target=ch['target']
        result[(model.j['nodes'][target['node']]['name'],target['path'])]=(sampler.get('interpolation','LINEAR'),model.acc(sampler['input']).tobytes(),model.acc(sampler['output']).tobytes())
    return result
assert channels(prior,'Walk')==channels(candidate,'Walk')
pc,cc=channels(prior,'Run'),channels(candidate,'Run')
changed=[list(k) for k in pc if pc[k]!=cc[k]]
assert changed==[['Forearm.R','rotation']]
assert cc[('Forearm.R','rotation')]==channels(source,'Run')[('Forearm.R','rotation')]
faces=np.array([4683,4685,14563,16133,25239,25240]);vertices=np.unique(source.faces[faces])
cases=[]
for t in [.14166666666666666,.16666666666666666,.5833333333333334,.6333333333333333]:
    a=source.pose(ai(source,'Run'),t)[0][vertices]
    b=candidate.pose(ai(candidate,'Run'),t)[0][vertices]
    assert np.array_equal(a,b)
    cases.append({'time_seconds':t,'positions_exactly_equal_source':True,'max_delta_m':float(np.linalg.norm(a-b,axis=1).max())})
out=Path('/tmp/havenline-rig-current-evidence/full_surface_v4');out.mkdir(parents=True,exist_ok=True)
report={'prior_sha256':scan.digest(prior.path),'candidate_sha256':scan.digest(candidate.path),'walk_all_channel_arrays_and_interpolations_exactly_unchanged':True,'same_nodes_skin_geometry':True,'run_changed_since_v3':changed,'run_forearm_right_exact_source_channel':True,'entire_v3_new_crossing_patch_faces':faces.tolist(),'patch_vertex_count':len(vertices),'patch_witness_cases':cases,'conclusion':'V3 Walk evidence reusable; every V3 new Run collision face now follows exactly the source at the witness times. Full V4 scan still required to check all changed surfaces.'}
scan.write_json(out/'revision-equivalence.json',report)
print(json.dumps(report),flush=True)

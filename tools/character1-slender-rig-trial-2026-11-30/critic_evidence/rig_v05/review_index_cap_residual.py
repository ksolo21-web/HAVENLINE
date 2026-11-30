"""Read-only independent finite-face review of the sampled Index DIP proposal."""
from pathlib import Path
from types import SimpleNamespace
import hashlib, json, os, sys
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools'))
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
import triangle_collision as C
from render_glb import GLB, render, sheet

BASE = ROOT / 'evidence/rig_v05/functional_thumb_opposition'
TRIAL = BASE / 'index_dip_sampled_support/samples_3'
OUT = HERE / 'index_cap_residual_review'
OUT.mkdir(exist_ok=True)
os.environ['RIG_CRITIC_RASTER_LIBRARY'] = str(ROOT / 'pipeline_tools/source_identity_raster.so')

def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def finite_context(a, b):
    n = np.cross(b[1]-b[0], b[2]-b[0])
    n /= np.linalg.norm(n)
    d = (a-b[0]) @ n
    p = a - d[:, None]*n
    c = np.linalg.lstsq(np.stack([b[1]-b[0], b[2]-b[0]], axis=1), (p-b[0]).T, rcond=None)[0].T
    bary = np.column_stack([1-c.sum(axis=1), c])
    poly = [np.r_[np.eye(3)[i], bary[i], d[i]] for i in range(3)]
    for k in range(3,6):
        if not poly:
            break
        output=[]; previous=poly[-1]
        for current in poly:
            before, after = previous[k], current[k]
            if (before >= 0) != (after >= 0):
                output.append(previous + before/(before-after)*(current-previous))
            if after >= 0:
                output.append(current)
            previous=current
        poly=output
    if not poly:
        return {'overlap':False}
    poly=np.array(poly)
    residual=float(np.max(np.abs(poly[:,:3]@a-poly[:,3:6]@b-poly[:,6,None]*n)))
    assert residual < 2e-12
    return {'overlap':True,'minimum_m':float(poly[:,6].min()),'maximum_m':float(poly[:,6].max()),'barycentric_reconstruction_residual_m':residual}

model=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb')
assert digest(model.path)=='52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
diagnostics=json.loads((TRIAL/'diagnostics.json').read_text())
manifest=json.loads((BASE/'functional_proposal_views/manifest.json').read_text())
for capture in manifest['captures']:
    assert digest(ROOT/capture['path'])==capture['sha256']
    assert digest(ROOT/capture['poseArchive'])==capture['poseSha256']

result={'scope':'Five sampled Left Index DIP cap contacts only; no whole-hand quality approval.',
        'source_candidate_sha256':digest(model.path),'diagnostic_sha256':digest(TRIAL/'diagnostics.json'),
        'helper_contract_sha256':digest(TRIAL/'helper_contract.json'),
        'hand_overlay_sha256':digest(TRIAL/'hand_weights_overlay.npz'),
        'verified_builder_captures':len(manifest['captures']), 'cases':[]}
for case in diagnostics['cases']:
    path=TRIAL/(case['case']+'.npz'); arrays=np.load(path); pos=arrays['positions']
    pairs=np.array([[x['detectedEvent']['face_a'],x['detectedEvent']['face_b']] for x in case['dipPhysicalContext']])
    events,stats=C.narrow(pos,model.faces,pairs,np.ones(len(model.faces),bool))
    assert len(events)==5
    row={'case':case['case'],'posed_array_sha256':digest(path),'events':[],'stats':stats}
    for context in case['dipPhysicalContext']:
        ev=context['detectedEvent']; fa,fb=ev['face_a'],ev['face_b']
        a,b=pos[model.faces[[fa,fb]]]
        assert np.array_equal(a,np.array(context['faceA']['posedPositionsM']))
        assert np.array_equal(b,np.array(context['faceB']['posedPositionsM']))
        observed=events[(min(fa,fb),max(fa,fb))]
        assert abs(observed['intersection_length_m']-ev['intersection_length_m']) < 1e-10
        both={}
        for label,first,last in [('a_to_b',a,b),('b_to_a',b,a)]:
            actual=finite_context(first,last); supplied=context['finiteProjectionContext'][label]
            for side in ['minimum','maximum']:
                assert abs(actual[side+'_m']-supplied[side]['signed_normal_distance_m']) < 1e-10
            both[label]=actual
        row['events'].append({'faces':[fa,fb], 'segment_length_m':ev['intersection_length_m'],
                              'local_surface_adjacency_steps':context['restEdgeAdjacencyStepsAtMost8'],
                              'finite_footprint_context':both})
    result['cases'].append(row)

current=np.load(TRIAL/'functional_index_endpoint.npz');before=np.load(BASE/'left_index_dip_volume/cmc5_baseline.npz')
focus_faces=np.unique(np.array([[x['detectedEvent']['face_a'],x['detectedEvent']['face_b']] for x in diagnostics['cases'][0]['dipPhysicalContext']]))
rows=np.unique(model.faces[focus_faces]); center=current['positions'][rows].mean(axis=0)
captures=[]; paths=[]
for state,arrays in [('before',before),('midpoint',current)]:
    proxy=SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,
                          pose=lambda *args,ar=arrays,**kwargs:(ar['positions'],ar['normals']))
    for angle,elevation in [(35,-20),(-35,-20),(0,-65),(180,0)]:
        path=OUT/f'index-cap-{state}-{angle}-{elevation}.png'
        render(proxy,path,angle=angle,elevation=elevation,center=center,span=.055,size=(800,800),caption=f'Index DIP cap | {state} | {angle}/{elevation} | actual full mesh')
        paths.append(path);captures.append({'path':str(path.relative_to(ROOT)),'sha256':digest(path),
                                         'state':state,'angle':angle,'elevation':elevation,'span_m':.055,'center_m':center.tolist()})
sheet(paths,OUT/'cap-before-after-eight-views.jpg',columns=4,thumb=(400,400))
result['independent_captures']=captures
result['status']='NUMERIC_CONTEXT_VERIFIED_VISUAL_DISPOSITION_PENDING'
result['method']='Independent float64 triangle recheck and projected-barycentric Sutherland-Hodgman finite-footprint calculation. Signed offsets are local oriented-plane context, not volume penetration depth.'
(OUT/'independent-cap-context.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps({'cases':len(result['cases']),'rechecked_pairs':sum(len(x['events']) for x in result['cases']),'new_views':len(captures),'output':str(OUT)}),flush=True)

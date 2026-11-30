"""Read-only collision diagnostic for two explicitly virtual C pose arrays."""
from pathlib import Path
import gzip
import hashlib
import json
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
sys.path.insert(0, str(ROOT / 'recovered_checkpoint/pipeline_tools'))
from render_glb import GLB
import full_surface_delta_scan as C
import conservative_aabb

model = GLB(ROOT / 'local_rig/character1-slender-rig-v05.glb')
assert hashlib.sha256(model.path.read_bytes()).hexdigest() == '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
run = next(i for i,a in enumerate(model.j['animations']) if a['name'] == 'Run')
directory = ROOT / 'evidence/rig_v05/garment_builder_review/virtual_support'
out = HERE/'virtual_coat_c';out.mkdir(exist_ok=True)
known = np.array([(83107,94267),(67981,98485),(67759,99177),(85523,86318),
                  (87124,87864),(69524,106038),(65524,100581)],dtype=np.int64)
known.sort(axis=1)
summary = {'kind':'VIRTUAL_POSE_PROPOSAL_NOT_EXPORTED_RIG',
           'base_candidate_sha256':'52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838',
           'scope':'All actually modified faces against the whole character; omitted faces have exactly unchanged vertices compared with the frozen v05 pose.',
           'approval':False,'poses':[]}


def describe(event, positions):
    a,b = [positions[model.faces[event[key]]] for key in ['face_a','face_b']]
    na,nb = np.cross(a[1]-a[0],a[2]-a[0]),np.cross(b[1]-b[0],b[2]-b[0])
    na/=np.linalg.norm(na);nb/=np.linalg.norm(nb)
    event.update(source_triangles=[model.pos[model.faces[event[k]]].tolist() for k in ['face_a','face_b']],
                 posed_triangles=[a.tolist(),b.tolist()],
                 oriented_triangle_normals=[na.tolist(),nb.tolist()],
                 a_to_b_plane_m=((a-b[0])@nb).tolist(),
                 b_to_a_plane_m=((b-a[0])@na).tolist())
    return event


for time,digest in [(.2,'a0fbedcc2498974a53fbbc9aefa440e7f1d00ea61bef599565d3ec9443b3d5ac'),
                    (.6,'655667396b8b162e6e133bce8c2afa4d8f3ee7d6b344a8630f64f5d8e540d4b0')]:
    path = directory/f'C_Run_{time:.3f}_surface.npz'
    assert hashlib.sha256(path.read_bytes()).hexdigest()==digest
    data = np.load(path)
    assert np.array_equal(data['faces'],model.faces)
    positions = data['positions'];base,_=model.pose(run,time)
    changed = np.any(positions != base,axis=1)
    faces_changed = np.any(changed[model.faces],axis=1)
    assert np.array_equal(positions[~changed],base[~changed])
    pairs=conservative_aabb.proposals(positions,model.faces,faces_changed,eps=C.EPS)
    events={};stats={}
    for offset in range(0,len(pairs),30000):
        found,counters=C.narrow(positions,model.faces,pairs[offset:offset+30000],faces_changed)
        events.update(found)
        for key,value in counters.items():stats[key]=stats.get(key,0)+int(value)
    with gzip.open(HERE/'collision_quick_with_transitions'/f'Run-{time:.6f}-events.json.gz','rt') as stream:
        previous={(e['face_a'],e['face_b']):e for e in json.load(stream)
                  if faces_changed[e['face_a']] or faces_changed[e['face_b']]}
    new={key:event for key,event in events.items() if key not in previous}
    top=sorted(events.values(),key=lambda e:(e['coplanar_overlap_area_m2'],e['intersection_length_m']),reverse=True)[:40]
    top=[describe(e,positions) for e in top]
    direct,_=C.narrow(positions,model.faces,known,np.ones(len(model.faces),bool))
    row={'time_s':time,'virtual_npz_sha256':digest,'changed_vertex_count':int(changed.sum()),
         'changed_face_count':int(faces_changed.sum()),'stats':stats,
         'same_scope_v05_event_count':len(previous),'candidate_event_count':len(events),
         'new_pair_ids_vs_v05':len(new),'known_pairs_still_intersecting':[list(k) for k in direct],
         'top_witnesses':top,'interpretation':'Pair identity alone does not classify a new physical collision. Segment length and infinite-plane offsets are not penetration depths.'}
    (out/f'C_Run_{time:.3f}_report.json').write_text(json.dumps(row,indent=2)+'\n')
    with gzip.open(out/f'C_Run_{time:.3f}_events.json.gz','wt') as stream:json.dump(list(events.values()),stream)
    summary['poses'].append({key:value for key,value in row.items() if key!='top_witnesses'})
    (out/'summary.json').write_text(json.dumps(summary,indent=2)+'\n')
    print(json.dumps(summary['poses'][-1]),flush=True)

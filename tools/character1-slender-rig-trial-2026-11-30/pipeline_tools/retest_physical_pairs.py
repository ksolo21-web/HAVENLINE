#!/usr/bin/env python3
"""Retest frozen collision witnesses on an exactly matching rest surface.

This bounded regression check does not establish full motion clearance.
Every face is verified against the recorded rest triangle before reuse.
"""
import argparse, hashlib, json, sys
from pathlib import Path
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
sys.path.insert(0,str(ROOT/'pipeline_tools'))
from render_glb import GLB
import triangle_collision as C

def digest(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def planes(a,b):
    def signed(p,q):
        n=np.cross(q[1]-q[0],q[2]-q[0]);n/=max(np.linalg.norm(n),1e-30)
        return ((p-q[0])@n).tolist()
    return {'a_vertex_distances_to_b_plane':signed(a,b),'b_vertex_distances_to_a_plane':signed(b,a)}

def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('candidate',type=Path);ap.add_argument('witnesses',type=Path);ap.add_argument('--out',type=Path,required=True);a=ap.parse_args()
    hashes={str(p):digest(p) for p in [a.candidate,a.witnesses]};m=GLB(a.candidate);prior=json.loads(a.witnesses.read_text());mask=np.ones(len(m.faces),bool);names={c['name']:i for i,c in enumerate(m.j['animations'])};rows=[];poses={}
    validation=C.synthetic_checks()
    for w in prior['witnesses']:
        pair=np.array(w['candidate_face_ids'],dtype=np.int64);tri=m.faces[pair];source=np.asarray(w['source_space_triangle_positions'])
        if not np.array_equal(m.pos[tri].astype(float),source):raise ValueError('Recorded rest-surface face correspondence failed')
        key=(w['clip'],w['time'])
        if key not in poses:poses[key]=m.pose(names[key[0]],key[1])[0]
        p=poses[key];events,stats=C.narrow(p,m.faces,pair.reshape(1,2),mask);oldplanes=w.get('candidate_signed_planes_m');newplanes=planes(*p[tri]);row={'clip':key[0],'time':key[1],'face_ids':pair.tolist(),'region':w['region'],'intersects':bool(events),'prior_intersection_length_m':w['intersection_length_m'],'events':list(events.values()),'signed_planes_m':newplanes};rows.append(row)
    assert hashes=={str(p):digest(p) for p in [a.candidate,a.witnesses]}
    report={'candidate_sha256':hashes[str(a.candidate)],'witness_file_sha256':hashes[str(a.witnesses)],'previous_candidate_sha256':prior['candidate_sha256'],'scope':'Recorded physical pairs only, exact same rest triangles; not full clearance approval','algorithm_validation':validation,'rows':rows,'tested_pairs':len(rows),'remaining_intersections':sum(r['intersects'] for r in rows),'inputs_unchanged':True}
    a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:report[k] for k in ['candidate_sha256','tested_pairs','remaining_intersections']}));print(json.dumps([{'clip':r['clip'],'time':r['time'],'face_ids':r['face_ids'],'region':r['region']} for r in rows if r['intersects']]))

if __name__=='__main__':main()

#!/usr/bin/env python3
"""Bounded source-relative intersection scan of the 100 grounded review poses."""
import collections
import gzip
import importlib.util
import json
from pathlib import Path
import sys
import time
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
import full_surface_delta_scan as scan

ROOT=Path('/dev/shm/5965ad90f4e4-v4-grounded-transitions')
manifest=json.loads((ROOT/'manifest.json').read_text())
assert len(manifest['transitions'])==4
assert manifest['candidate']['sha256']=='0a164a31f353e4b249e9084e27100fb76e200b3a81396c9dd4c01f4c864d6f75'
assert manifest['source']['sha256']==scan.SOURCE_HASH
for item in ['candidate','source']:assert scan.digest(manifest[item]['path'])==manifest[item]['sha256']
spec=importlib.util.spec_from_file_location('rig_cpu',scan.RENDERER)
mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
source=mod.GLB(manifest['source']['path'])
candidate=mod.GLB(manifest['candidate']['path'])
assert source.j['nodes']==candidate.j['nodes']
assert np.array_equal(source.faces,candidate.faces)
names={'Forearm.L','Hand.L','Hand.R'}
descendants={i for i,n in enumerate(source.j['nodes']) if n.get('name') in names}
assert len(descendants)==3
while True:
    old=len(descendants)
    for node in list(descendants):descendants.update(source.j['nodes'][node].get('children',[]))
    if len(descendants)==old:break
affected_joints=np.array([n in descendants for n in source.skin['joints']])
affected_vertices=(affected_joints[source.joints]&(source.weights>0)).any(1)
affected_faces=affected_vertices[source.faces].any(1)
out=ROOT/'collision_scan';out.mkdir(exist_ok=True)
report={'candidate_sha256':manifest['candidate']['sha256'],'source_sha256':manifest['source']['sha256'],'status':'RUNNING','pose_count':100,'sample_frequency_hz':120,'affected_vertices':int(affected_vertices.sum()),'affected_faces':int(affected_faces.sum()),'all_faces_against':len(source.faces),'method':'Conservative float64 closed AABB hierarchy, bidirectional segment/triangle and coplanar convex clipping. Boundary-only contacts excluded; actual witnesses retained.','omission_rule':'Both faces uninfluenced by three changed tracks; every omitted vertex must equal source exactly in each blended, grounded pose.','grounding_relation':'Uniform identical Y translation on source/candidate; relative triangle geometry unchanged.','synthetic_checks':scan.synthetic_checks(),'limits':['100 discrete poses across four explicit0.2s transitions, not all possible phase combinations or a continuous swept test.','Segment length is not penetration depth.','Source-preserved original overlaps are not automatically approved.'],'transitions':[]}
witnesses=[];total_candidate=total_source=total_new=total_shared=0;max_growth=0.;max_area_growth=0.;degenerate=0
started=time.monotonic()
with gzip.open(out/'events.jsonl.gz','wt') as log:
    for tr in manifest['transitions']:
        data=np.load(tr['surface_archive'])
        assert data['candidate_corrected_positions'].shape==(25,len(source.pos),3)
        item={'name':tr['name'],'poses':25,'candidate_events':0,'source_events':0,'new_pairs_occurrences':0,'shared_occurrences':0,'max_shared_segment_increase_m':0.,'max_shared_area_increase_m2':0.,'omitted_vertices_exact':True}
        for ti,t in enumerate(data['times']):
            cp=data['candidate_corrected_positions'][ti];sp=data['source_corrected_positions'][ti]
            assert np.array_equal(cp[~affected_vertices],sp[~affected_vertices])
            for key in ['candidate','source']:
                raw=data[key+'_raw_positions'][ti];corr=data[key+'_corrected_positions'][ti]
                shift=corr-raw
                assert np.array_equal(corr[:,[0,2]],raw[:,[0,2]])
                assert np.ptp(shift[:,1])<1e-14
            ce,cs=scan.scan(cp,source.faces,affected_faces);se,ss=scan.scan(sp,source.faces,affected_faces)
            degenerate+=cs['degenerate_pairs_unclassified']+ss['degenerate_pairs_unclassified']
            ck,sk=set(ce),set(se);new=ck-sk
            item['candidate_events']+=len(ck);item['source_events']+=len(sk);item['new_pairs_occurrences']+=len(new);item['shared_occurrences']+=len(ck&sk)
            for pair in sorted(ck|sk):
                event={'transition':tr['name'],'sample':ti,'time_seconds':float(t),'candidate':ce.get(pair),'source_same_time':se.get(pair),'new_pair':pair in new}
                log.write(json.dumps(event,separators=(',',':'))+'\n')
                if pair in new:witnesses.append(event)
                if pair in ck&sk:
                    growth=ce[pair]['intersection_length_m']-se[pair]['intersection_length_m']
                    area_growth=ce[pair]['coplanar_overlap_area_m2']-se[pair]['coplanar_overlap_area_m2']
                    item['max_shared_segment_increase_m']=max(item['max_shared_segment_increase_m'],growth)
                    item['max_shared_area_increase_m2']=max(item['max_shared_area_increase_m2'],area_growth)
            if ti in [0,12,24]:print(json.dumps({'transition':tr['name'],'pose':ti+1,'required':25,'candidate_events':len(ce),'source_events':len(se),'new_events':len(new)}),flush=True)
        total_candidate+=item['candidate_events'];total_source+=item['source_events'];total_new+=item['new_pairs_occurrences'];total_shared+=item['shared_occurrences'];max_growth=max(max_growth,item['max_shared_segment_increase_m']);max_area_growth=max(max_area_growth,item['max_shared_area_increase_m2'])
        report['transitions'].append(item)
        scan.write_json(out/'summary.json',report)
report.update({'status':'SCAN_COMPLETE_CRITIC_DISPOSITION_REQUIRED','total_candidate_events':total_candidate,'total_source_events':total_source,'total_new_event_occurrences':total_new,'total_shared_event_occurrences':total_shared,'maximum_shared_segment_increase_m':max_growth,'maximum_shared_area_increase_m2':max_area_growth,'degenerate_pairs_unclassified':degenerate,'all_omitted_vertices_exact_source':True,'elapsed_seconds':time.monotonic()-started})
for item in ['candidate','source']:assert scan.digest(manifest[item]['path'])==manifest[item]['sha256']
report['GLB_hashes_unchanged']=True
scan.write_json(out/'summary.json',report);scan.write_json(out/'new-witnesses.json',witnesses)
print(json.dumps(report),flush=True)

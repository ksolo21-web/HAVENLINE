#!/usr/bin/env python3
"""Read-only baseline contact witnesses; does not approve original overlaps."""
import collections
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
assert scan.digest(source.path)==scan.SOURCE_HASH
names=[source.j['nodes'][i].get('name','') for i in source.skin['joints']]
def influences(face):
    weights=collections.defaultdict(float)
    for vertex in source.faces[face]:
        for joint,weight in zip(source.joints[vertex],source.weights[vertex]):
            if weight>0:weights[names[joint]]+=float(weight)/3
    return dict(sorted(weights.items(),key=lambda x:-x[1]))
def region(face):
    weights=influences(face);bone=next(iter(weights))
    if bone.startswith('Boot') or bone.startswith(('Foot.','Toe.')):return 'boot_or_trouser_cuff'
    if bone.startswith(('Shin.','Thigh.')):return 'leg'
    if bone.startswith(('Forearm.','UpperArm.','Clavicle.')):return 'sleeve_or_shoulder'
    if bone.startswith(('Hand.','Thumb','Index','Middle','Ring','Pinky')):return 'glove'
    if bone in {'Pelvis','Spine','Chest'}:return 'coat_or_torso'
    if bone in {'Head','Neck'}:return 'head_or_neck'
    return bone
out=Path('/tmp/havenline-rig-current-evidence/source_baseline_contacts');out.mkdir(parents=True,exist_ok=True)
report={'source_sha256':scan.SOURCE_HASH,'scope':'Entire25333-triangle source mesh at rest and two focused poses, not a complete-cycle baseline audit','method':'Conservative float64 AABB + bidirectional segment/triangle + coplanar overlap. Shared-boundary-only contacts excluded.','interpretation':['Original overlap is not automatically intentional or approved.','Dominant skin-bone region is an anatomical inference, not a material/component label.','Intersection segment length is not penetration depth.','These baseline witnesses require visual interpretation; a full source-relative scan separately proves no introduced defects in changed surfaces.'],'poses':[]}
for clip,t in [(None,0.),('Walk',.5833333358168602),('Run',.6333333333333333)]:
    ai=None if clip is None else next(i for i,a in enumerate(source.j['animations']) if a.get('name')==clip)
    vertices=source.pose(ai,t)[0]
    events,stats=scan.scan(vertices,source.faces,np.ones(len(source.faces),bool))
    by_region=collections.defaultdict(list)
    for event in events.values():
        fa,fb=event['face_a'],event['face_b']
        key=' / '.join(sorted([region(fa),region(fb)]))
        by_region[key].append(event)
    groups=[]
    for name,es in sorted(by_region.items()):
        es.sort(key=lambda e:e['intersection_length_m'],reverse=True)
        examples=[]
        for event in es[:2]:
            fa,fb=event['face_a'],event['face_b']
            examples.append({**event,'shared_vertex_indices':sorted(set(map(int,source.faces[fa]))&set(map(int,source.faces[fb]))),'dominant_original_weights_a':influences(fa),'dominant_original_weights_b':influences(fb),'rest_bounds_a':[source.pos[source.faces[fa]].min(0).tolist(),source.pos[source.faces[fa]].max(0).tolist()],'rest_bounds_b':[source.pos[source.faces[fb]].min(0).tolist(),source.pos[source.faces[fb]].max(0).tolist()],'classification':'Confirmed original surface intersection; anatomical/topology information supplied for critic disposition; intent not inferred.'})
        groups.append({'region_pair':name,'event_count':len(es),'max_segment_length_m':es[0]['intersection_length_m'],'examples':examples})
    item={'clip':clip or 'rest','time_seconds':t,'stats':stats,'region_groups':groups}
    report['poses'].append(item)
    scan.write_json(out/'baseline-contact-summary.json',report)
    print(json.dumps({'clip':item['clip'],'time_seconds':t,'events':len(events),'groups':[{'region':g['region_pair'],'count':g['event_count'],'max_segment_mm':g['max_segment_length_m']*1000} for g in groups]}),flush=True)

from pathlib import Path
import json,sys,hashlib,datetime,numpy as np
H=Path(__file__).resolve().parent;R=H.parents[1];sys.path.insert(0,str(R/'pipeline_tools/deps'));from render_glb import GLB
P=R/'local_rig/character1-slender-rig-v05.glb';sha='52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838';assert hashlib.sha256(P.read_bytes()).hexdigest()==sha;m=GLB(P)
parts=json.loads((R/'critic_evidence/rig_v04/whole-rig-ledger.json').read_text())['parts'];mp={p['id']:p for p in parts}
for side in ['L','R']:
 for part,joint in [('sleeve.'+side,'SleeveSupport.'+side),('coat_front_hem','FrontHem.'+side),('coat_rear_hem','BackHem.'+side),('thumb.'+side,'ThumbSupport.'+side),('knee.'+side,'KneeSupport.'+side)]:
  if joint not in mp[part]['joints']:mp[part]['joints'].append(joint)
actual={m.j['nodes'][n]['name'] for n in m.skin['joints']};assert actual<={j for p in parts for j in p['joints']}
clips=[a['name'] for a in m.j['animations']];checks=[];report=H/'V05-Targeted-Independent-Review.md';ctxpath=H/'collision_quick_with_transitions/physical-context.json';evbase=[str(report),str(ctxpath)]
for p in parts:
 for clip in clips:
  for typ in ['transforms','deformation','clearance','temporal']:
   status='UNTESTED';finding='Full current-hash release coverage remains incomplete; representative screen stopped on decisive failures.';ev=[str(report)]
   if typ=='clearance' and clip in ['Walk','WalkForward'] and p['id'] in ['jacket_body','coat_front_hem']:
    status='FAIL';finding='Current inner front-hem surface crossings at Walk.30/.72; exact prior underarm crossing is repaired.';ev=evbase
   if typ in ['clearance','deformation'] and clip in ['Run','RunForward'] and p['id'] in ['jacket_body','coat_front_hem','coat_rear_hem']:
    status='FAIL';finding='Connected garment returns stretch up to135.509mm from11.491mm, with true surface crossings and visibly distorted inner/rear hem.';ev=evbase+[str(H/'inner-return-independent-witnesses.json'),str(H/'forward-witness-equivalence.json')]
   if typ=='clearance' and clip in ['Run','RunForward'] and p['id'] in ['sleeve.R','elbow.R','knee.L','knee.R']:
    status='FAIL';finding='Current secondary sleeve/elbow or thigh/calf surfaces intersect; clearing old isolated pairs does not clear the physical neighborhood.';ev=evbase
   if typ=='clearance' and clip=='HandRanges' and p['id'] in ['thumb.L','thumb.R','glove_palm.R']:
    status='FAIL';finding='Current retained thumb-root surfaces intersect in index/little-directed opposition and grip; proximal field repair is pending.';ev=evbase
   checks.append({'part':p['id'],'clip':clip,'check':typ,'status':status,'finding':finding,'evidence':ev})
for clip in clips:
 for typ in ['loop_continuity','contact','motion_intent']:checks.append({'part':'*','clip':clip,'check':typ,'status':'UNTESTED','finding':'No complete current-hash playback/contact/temporal approval inferred from previous candidates.','evidence':[str(report)]})
for typ in ['preservation','skeleton_integrity','animation_integrity','export_integrity','transitions']:
 status='PASS' if typ=='preservation' else ('FAIL' if typ=='transitions' else 'UNTESTED')
 checks.append({'part':'*','clip':'*','check':typ,'status':status,'finding':'Exact source plus bounded hand repair/static topology passes; raw mixes fail ground/relative surface checks; other complete export/rig gates remain untested.','evidence':[str(H/'bounded-repair-independent-verification.json'),str(report),str(H/'collision_quick_with_transitions/summary.json')]})
ledger={'candidate':{'path':str(P),'sha256':sha},'score':None,'status':'REJECTED_TARGETED_SCREEN_RELEASE_INCOMPLETE','independent_critic':'/root/rig_critic','threshold':{'strictly_greater_than':9.0,'motion_minimum':9.5,'target':10},'parts':parts,'clips':clips,'checks':checks,'all_skin_joints':sorted(actual),'release_approved':False,'score_meaning':'No score assigned to incomplete release review; specific repairs do not average away new failures.'};(H/'whole-rig-ledger.json').write_text(json.dumps(ledger,indent=2)+'\n')
fmap=np.load(R/'local_rig/hand_repair_candidate_v02.repair-face-map.npz')['retained_source_face_ids'];ctx=json.loads(ctxpath.read_text());frozen=[]
for row in ctx['poses']:
 for group in row['regions']:
  for e in group['top_witnesses']:
   fs=[e['face_a'],e['face_b']];frozen.append({'clip_or_mix':row['clip'],'time':row['time'],'region':group['region'],'candidate_face_ids':fs,'original_source_face_ids':[int(fmap[f]) if f<len(fmap) else None for f in fs],'candidate_vertex_ids':[m.faces[f].tolist() for f in fs],'source_space_triangle_positions':[m.pos[m.faces[f]].tolist() for f in fs],'intersection_length_m':e['intersection_length_m'],'candidate_signed_planes_m':e['candidate_signed_planes_m'],'interpretation':'Segment length is not penetration depth. Follow actual frozen surfaces and source coordinates across revisions.'})
(H/'collision_quick_with_transitions/frozen-physical-witnesses.json').write_text(json.dumps({'candidate_sha256':sha,'witnesses':frozen},indent=2)+'\n')
counts={s:sum(x['status']==s for x in checks) for s in ['PASS','FAIL','UNTESTED']};checkpoint={'candidate_sha256':sha,'status':'REJECTED_TARGETED_SCREEN_REPAIR_REQUIRED','score':None,'release_approved':False,'parts':len(parts),'joints':len(actual),'clips':len(clips),'ledger_rows':len(checks),'row_counts':counts,'actual_v05_garment_views_inspected':8,'collision_poses_screened':15,'full_current_hash_cycles_independently_reviewed':0,'next_action':'Repair coherent garment returns and proximal thumb field; preserve cap/underarm improvements; retest all frozen witnesses and transition extrema on next frozen export before dense/full playback review.'};(H/'review-checkpoint.json').write_text(json.dumps(checkpoint,indent=2)+'\n')
reqpath=R/'critic_evidence/review-requirements.json';req=json.loads(reqpath.read_text());req.update(status='V05_REJECTED_TARGETED_SCREEN',candidate={'path':str(P),'sha256':sha},score=None,next_action=checkpoint['next_action'],updated_utc=datetime.datetime.now(datetime.timezone.utc).isoformat())
for mile in req['milestones']:
 if mile['id']=='R1':mile['status']='PASS_BOUNDED_STATIC_PRESERVATION_AND_TOPOLOGY'
 if mile['id']=='M1':mile['status']='FAIL_INNER_COAT_RETURN_STRAIN_AND_SECONDARY_LIMB_CONTACTS'
 if mile['id']=='H1':mile['status']='FAIL_THUMB_ROOT_CAP_PRIOR_FOLD_FIXED_REMAINING_COVERAGE_UNTESTED'
 if mile['id']=='G1':mile['status']='BLOCKED_REPAIR_REQUIRED'
reqpath.write_text(json.dumps(req,indent=2)+'\n');(R/'critic_evidence/review-checkpoint.json').write_text(json.dumps(checkpoint,indent=2)+'\n');print(json.dumps(checkpoint))

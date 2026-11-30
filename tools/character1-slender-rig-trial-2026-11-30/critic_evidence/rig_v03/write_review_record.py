from pathlib import Path
import json,sys,hashlib,datetime,numpy as np
H=Path(__file__).resolve().parent;R=H.parents[1];sys.path.insert(0,str(R/'pipeline_tools/deps'));from render_glb import GLB
P=R/'local_rig/character1-slender-rig-v03.glb';sha='4d8ed29fd568c6689c33d8e18d5f6f3b7998fd2a5eb370a6102c482ba24d9c7a';assert hashlib.sha256(P.read_bytes()).hexdigest()==sha;m=GLB(P)
parts=[{'id':i,'joints':j} for i,j in [('root_pelvis',['Root','Hips']),('spine_torso',['Spine','Chest','UpperChest']),('neck',['Neck']),('head',['Head','HeadEnd']),('face',[]),('hair',[]),('eyewear',[]),('hood_collar',[]),('jacket_body',[]),('belt_buckle',[]),('coat_front_hem',[]),('coat_rear_hem',[])]]
for s in ['L','R']:
 for i,j in [('clavicle',['Clavicle']),('upper_arm',['UpperArm']),('elbow',['Forearm']),('forearm',['Forearm']),('wrist',['Hand']),('glove_palm',['Hand','Palm']),('shoulder_panel',[]),('sleeve',[]),('wrist_cuff',[]),('hip_thigh',['UpperLeg']),('knee',['LowerLeg']),('calf',['LowerLeg']),('ankle',['Foot']),('heel_sole',['Foot']),('forefoot_toe',['Toe','ToeEnd']),('boot_shaft',[]),('boot_fleece',[]),('trouser_pocket',[]),('knee_pad',[])]:parts.append({'id':i+'.'+s,'joints':[a+'.'+s for a in j]})
 for f in ['Index','Middle','Ring','Little','Thumb']:parts.append({'id':f.lower()+'.'+s,'joints':[f+str(k)+'.'+s for k in [1,2,3]]+[f+'Tip.'+s]})
actual={m.j['nodes'][n]['name'] for n in m.skin['joints']};mapped={j for p in parts for j in p['joints']};assert actual<=mapped,(actual-mapped)
clips=[a['name'] for a in m.j['animations']];checks=[];report=H/'V03-Independent-Review.md'
for p in parts:
 for clip in clips:
  for typ in ['transforms','deformation','clearance','temporal']:
   status='UNTESTED';why='This diagnostic was stopped on demonstrated failures before a complete release ledger could be cleared.';ev=[str(report)]
   if typ=='clearance' and clip in ['Walk','WalkForward','Run','RunForward'] and p['id'] in ['jacket_body','sleeve.L','sleeve.R']:
    status='FAIL';why='Actual non-shared-boundary sleeve/torso crossings in representative base poses; Forward paired geometry equivalent within 6.8e-8 m.';ev+=[str(H/'collision_quick/physical-context.json')]
   if typ=='clearance' and clip in ['Run','RunForward'] and p['id'] in ['coat_front_hem','hip_thigh.R','knee.L']:
    status='FAIL';why='Confirmed new coat/thigh or back-knee local fold crossing; exact physical witness retained.';ev+=[str(H/'collision_quick/physical-context.json')]
   if typ in ['deformation','clearance'] and clip in ['FingerProbe','HandRanges'] and p['id'] in ['middle.L','ring.L','ring.R','little.R']:
    status='FAIL';why='Repaired-wall differential digit ownership and new moving cap folds; see exact witnesses, not a score inferred from names.';ev += [str(H/'collision_quick/physical-context.json'),str(R/'evidence/rig_v03/numerics/edge-witness-details.json')]
   if typ in ['deformation','clearance'] and clip=='HandRanges' and p['id'] in ['thumb.L','thumb.R','glove_palm.L','glove_palm.R']:
    status='FAIL';why='Opposition visibly creases thumb root into palm; true thumb/palm intersection at 6.85 s.';ev += [str(H/'collision_quick/physical-context.json'),str(R/'evidence/rig_v03/hand_builder_review/extrema/HandRanges_thumb_little_6.850.jpg')]
   checks.append({'part':p['id'],'clip':clip,'check':typ,'status':status,'evidence':ev,'finding':why})
for clip in clips:
 for typ in ['loop_continuity','contact','motion_intent']:
  status='UNTESTED';ev=[str(report)]
  if clip in ['Walk','Run','WalkForward','RunForward'] and typ in ['loop_continuity','motion_intent']:
   status='PASS';ev +=[str(H/'contact-temporal-review.json'),str(H/'cycle-manifest.json')]
  checks.append({'part':'*','clip':clip,'check':typ,'status':status,'evidence':ev,'scope':'Offline diagnostic only; Forward loop continuity is modulo its explicit net root travel, never an uncorrected reset.'})
for typ in ['preservation','skeleton_integrity','animation_integrity','export_integrity']:
 checks.append({'part':'*','clip':'*','check':typ,'status':'PASS' if typ in ['preservation','export_integrity'] else 'UNTESTED','evidence':[str(H/'bounded-repair-independent-verification.json'),str(report)],'scope':'Preservation is exact original source plus explicit bounded copy-only hand repair; export reopened in evaluator and native Blender. Full transform/range quality is not inferred.'})
ledger={'candidate':{'path':str(P),'sha256':sha},'score':6.0,'status':'REJECTED_DIAGNOSTIC_INCOMPLETE_RELEASE_REVIEW','independent_critic':'/root/rig_critic','threshold':{'strictly_greater_than':9.0,'motion_minimum':9.5,'target':10},'parts':parts,'clips':clips,'checks':checks,'all_skin_joints':sorted(actual),'release_approved':False,'score_meaning':'Observable body/hand defects keep this candidate below release; untested rows are not averaged away. No prior character score reused.'}
(H/'whole-rig-ledger.json').write_text(json.dumps(ledger,indent=2)+'\n')
# Freeze physical witnesses with original-body face correspondence. Rebuilt cap topology must be remapped by source-space region, never by new weights alone.
fmap=np.load(R/'local_rig/hand_repair_candidate_v01.repair-face-map.npz')['retained_source_face_ids'];ctx=json.loads((H/'collision_quick/physical-context.json').read_text());frozen=[]
for row in ctx['poses']:
 for group in row['regions']:
  for e in group['top_witnesses']:
   fids=[e['face_a'],e['face_b']];frozen.append({'clip':row['clip'],'time':row['time'],'region':group['region'],'candidate_face_ids':fids,'original_source_face_ids':[int(fmap[f]) if f<len(fmap) else None for f in fids],'candidate_vertex_ids':[m.faces[f].tolist() for f in fids],'source_space_triangle_positions':[m.pos[m.faces[f]].tolist() for f in fids],'intersection_length_m':e['intersection_length_m'],'candidate_signed_planes_m':e['candidate_signed_planes_m'],'interpretation':'Length is not penetration depth; compare signed planes, physical neighborhood, rest and actual views. Existing boundary-only contacts were excluded.'})
(H/'collision_quick/frozen-physical-witnesses.json').write_text(json.dumps({'candidate_sha256':sha,'original_source_sha256':'a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634','witnesses':frozen},indent=2)+'\n')
report.write_text('''# V03 — independent rig review

**REJECTED. Diagnostic score: 6.0/10; no release or production approval.** The body/contact repairs improve the initial trial, but functioning fingers and physical surface clearance still fail. The complete release review was stopped after concrete failures; its remaining rows are explicitly UNTESTED, not assumed passed.

Candidate: `local_rig/character1-slender-rig-v03.glb`  
SHA256: `4d8ed29fd568c6689c33d8e18d5f6f3b7998fd2a5eb370a6102c482ba24d9c7a`.

This is a locally fitted rig on the explicitly selected Meshy A character. It is not a successful fresh Meshy auto-rig. It has 68 joints and six supplied clips: Walk/WalkForward 1.200000048 s, Run/RunForward 0.800000012 s, FingerProbe 8 s and HandRanges 9.399999619 s. Forward clips are explicit +Z contact references; no active character replacement or runtime behavior is approved.

## Evidence actually inspected

The critic generated 1,240 actual body frames, 40 complete view sequences/videos, and inspected all 20 base-cycle sequences: six whole-body plus front, rear and both side lower-body directions for each of Walk and Run. The complete fixed-world right-side WalkForward and RunForward sequences were also inspected. Thus 22 of the captured 40 sequences were visually reviewed. Numerical paired-pose comparison has at most 6.8e-8 m residual after declared root travel; in-place treadmill motion was not mislabeled as world-space sliding.

Fourteen static original/repaired views were inspected. The critic also inspected both-hand dorsal/palm/edge HandRanges closure at 2.70 s and opposition at 6.85 s (12 actual hand views), native Blender PBR Run front-quarter at 0.20 s and Walk rear-quarter at 0.30 s, and twelve newly rendered full-mesh collision closeups for four physical body regions. Hand-builder closeups isolate the hand/near-cuff subset: their jagged outer cuff cut is a rendering boundary, not a diagnosed mesh hole. Full hand-motion capture was not completed after v03 was rejected.

Independent contact/temporal scans include at least 120 Hz sampling plus all exported keys. A second agent's complete skin scan covers all six clips and 2,578 poses. The critic's actual whole-triangle collision screen covers rest and five representative motion poses; it is not a dense clearance certification. It uses conservative float64 AABB proposals, edges in both directions, coplanar clipping, and excludes shared-boundary-only contact. Synthetic cases and BVH/brute-force agreement were retested. Dense collision work was intentionally not expanded on this known-failing revision.

## Improvements verified

- **Bounded preservation passes.** Original source A remains hash-identical. All original vertex rows, original faces outside the declared hand repair, material/texture/sampler definitions and embedded image bytes are exact. The repair removes 671 original hand faces and adds 2,895 vertex rows / 3,875 faces. Its 183,736-face welded surface has zero boundary edges, nonmanifold edges, inconsistent shared-edge orientation, collapsed/zero-area or duplicate geometric triangles. Original outer glove shape and identity are retained. This is not a claim that the repaired whole mesh is byte-identical to the original.
- **Walk posture improves.** Stance knee minimum is about 9.5 degrees instead of about 40, and the median is about 28 degrees. Complete body and leg views show improved extension, stable knee direction and no gross ankle convergence, leg crossing or sole collapse.
- **Sampled ground penetration is removed.** Minimum sole offsets in the independently evaluated body clips are positive, about +0.326 to +0.487 mm against the fixed source floor Y=-0.9519140124320984. No per-frame vertical correction concealed the result.
- **The loop kink is repaired.** At a 0.1 ms one-sided evaluation interval the maximum endpoint velocity difference is approximately 0.00030 m/s for Walk and 0.00185 m/s for Run, decreasing as the interval shrinks. Endpoint pose continuity and declared Forward travel are preserved.
- **Actual forefoot articulation is visible.** Physical heel/ball/toe bands bend by roughly 17.5 degrees beyond the rest sole angle in Walk and 20.9 degrees in Run; this is supported by both side sequences, not just named toe bones.

Near-floor material-point displacement remains measurable during toe-off. With the 0.5 mm declared sole clearance and a 0.25 mm additional near-contact band, maximum examples are about 5.44 mm Walk and 6.20 mm Run. They occur during rolling/sole blending, so those numbers are not blanket proof of skating. Whole contact acceptance remains unapproved pending the final complete scope; a positive minimum Y alone does not clear it.

## Demonstrated failures and next retests

1. **Differential finger ownership tears the repaired wall.** The complete numerical scan identifies source/copy edge 54473–100738 at FingerProbe 1.70 s stretching from 0.385 mm to about 33.09 mm. The two connected points were assigned to different digits despite lying on the same sloped slot wall. Use topology-consistent digit ownership and continuous matching boundary weights. Retest all ten isolated pulses, all repaired boundary rings and the full hand range; do not merely remove the diagnostic.
2. **Moving cap walls fold and cross.** HandRanges 2.70 s has confirmed cap crossings such as faces 183102/183130, whose surface contains mixed Middle and Ring influences; FingerProbe 7.10 s shows right ring/little cap crossings. Long cap triangles also span multiple knuckle stations. The builder is testing denser strips and actual joint stations together with corrected ownership. The longest current segment, 56.84 mm between faces 183265/183267 in relaxed body motion, has only about 0.0006 mm local plane deviation: it must not be advertised as 56 mm penetration or as the strongest visible defect.
3. **Thumb opposition folds into the palm.** Both-hand closeups at HandRanges 6.85 s show the root crease; right thumb/palm faces 108394/109010 truly intersect. Original points lie on separate thumb and palm surfaces. The present large CMC yaw lacks corresponding palmar clearance. Test composed abduction/flexion and opposition, preserving a useful range and volume rather than deleting the failing pose.
4. **Sleeve/torso clearance fails.** Run 0.20 s faces 32914/43217 and Walk 0.30 s faces 58888/73787 cross inside the compressed underarm region. Signed-plane witnesses are on the millimetre scale; contextual renders locate the pinched fold. Retest proposed shoulder/arm clearance changes for both intersection removal and a believable arm posture.
5. **Coat/thigh and knee-fold contacts remain.** Run 0.20 s faces 70603/100815 intersect near the lifted front coat hem/upper thigh. A smaller new back-of-left-knee fold crossing, faces 126240/126600, has local signed-plane deviation up to about 0.202 mm. The latter is less conspicuous visually but is retained for explicit retest, not silently marked clear. Smooth anatomical support and cloth transitions must preserve pad, pocket, hem and boot shapes while fixing contact.

Intersection segment length is not volume penetration depth. `collision_quick/physical-context.json` contains signed-plane context; `frozen-physical-witnesses.json` preserves original body face correspondence and actual triangle coordinates so new topology/weight masks cannot hide the same physical region. The right-hand cap subdivision changes face IDs, so those regions must be remapped explicitly.

## Release boundary

The 60-part × 6-clip ledger explicitly inventories all 68 joints and the visible body, fingers, garments and attachments. Its required rows include FAIL and UNTESTED statuses; no score can override them. Transitions, complete six-angle full hand playback, dense full-surface clearance and a completed final temporal/extrema audit remain unapproved. Retain the approved original source and all failed evidence. Review the next frozen hash freshly; carry forward only mathematically verified unchanged evidence and never carry forward this score as a new approval.
''')
counts={s:sum(x['status']==s for x in checks) for s in ['PASS','FAIL','UNTESTED']};checkpoint={'candidate_sha256':sha,'status':'REJECTED_REPAIR_REQUIRED','score':6.0,'release_approved':False,'parts':len(parts),'joints':len(actual),'clips':len(clips),'ledger_rows':len(checks),'row_counts':counts,'captured_body_frames':1240,'captured_body_sequences':40,'inspected_body_sequences':22,'next_action':'Retest next frozen candidate at preserved physical failures first, then complete all mandatory whole-rig, hand, collision and transition evidence.'};(H/'review-checkpoint.json').write_text(json.dumps(checkpoint,indent=2)+'\n')
reqpath=R/'critic_evidence/review-requirements.json';req=json.loads(reqpath.read_text());req['status']='V03_REJECTED_REPAIR_REQUIRED';req['candidate']={'path':str(P),'sha256':sha};req['score']=6.0;req['next_action']=checkpoint['next_action'];req['updated_utc']=datetime.datetime.now(datetime.timezone.utc).isoformat()
for mile in req['milestones']:
 if mile['id']=='R1':mile['status']='PASS_BOUNDED_PRESERVATION_AND_REOPENED_EXPORT'
 if mile['id']=='M1':mile['status']='FAIL_PHYSICAL_CLEARANCE_REMAINING_COVERAGE_UNTESTED'
 if mile['id']=='H1':mile['status']='FAIL_FINGER_WALL_OWNERSHIP_AND_THUMB_PALM'
 if mile['id']=='G1':mile['status']='BLOCKED_REPAIR_REQUIRED'
reqpath.write_text(json.dumps(req,indent=2)+'\n');(R/'critic_evidence/review-checkpoint.json').write_text(json.dumps(checkpoint,indent=2)+'\n');print(json.dumps(checkpoint))

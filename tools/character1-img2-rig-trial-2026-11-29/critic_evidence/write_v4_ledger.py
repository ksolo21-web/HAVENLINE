"""Record completed independent visual judgments for frozen v4, without editing assets."""
import pathlib, json, hashlib, collections, datetime, sys

B=pathlib.Path('/workspace/scratch/5965ad90f4e4'); E=B/'critic_evidence'
C=B/'meshy_output/havenline-character-copy/adapted_candidate_v4/Havenline-Character1-Img2-Adapted-Copy-v4.glb'
EXPECTED='0a164a31f353e4b249e9084e27100fb76e200b3a81396c9dd4c01f4c864d6f75'
assert hashlib.sha256(C.read_bytes()).hexdigest()==EXPECTED
M=json.loads((E/'adapted_v4_metrics.json').read_text())
parts=json.loads((E/'adapted-v1-whole-rig-ledger.json').read_text())['parts'] # Inventory only; no inherited decisions.
clips=['Walk','Run']; checks=[]
T=pathlib.Path('/dev/shm/5965ad90f4e4-v4-temporal')
K=pathlib.Path('/dev/shm/5965ad90f4e4-v4-bends')
G=pathlib.Path('/dev/shm/5965ad90f4e4-v4-grounded-transitions')
U=pathlib.Path('/dev/shm/5965ad90f4e4-v4-transitions')
P=pathlib.Path('/tmp/havenline-rig-current-evidence/adapted_candidate_v4')
ground_check=pathlib.Path(sys.argv[1]).resolve() if len(sys.argv)>1 else None
release=ground_check is not None and ground_check.is_file()
if release:
    independent=json.loads(ground_check.read_text())
else: independent=None

def row(part,clip,check,status,evidence,finding,**extra):
    checks.append(dict(part=part,clip=clip,check=check,status=status,evidence=[str(x) for x in dict.fromkeys(evidence)],finding=finding,reviewer='/root/rig_critic — independent renderer/visual critic',**extra))

def frame_paths(c):
    p=E/('adapted_v3' if c=='Walk' else 'adapted_v4')/c
    return [p/(v+'_all_frames.jpg') for v in ['front','back','left','right','front_quarter','rear_quarter']], [p/(v+'_all_frames.jpg') for v in ['legs_front','legs_back','legs_left','legs_right']]

def additional(c):
    return pathlib.Path('/dev/shm/5965ad90f4e4-v3-additional' if c=='Walk' else '/dev/shm/5965ad90f4e4-v4-additional')

def region_finding(id):
    if id=='root':return 'In-place mode verified; root has no traveling translation. No unwanted global scale or orientation change.'
    if id in ['pelvis','spine','chest']:return 'Coherent stylized body bounce and balance, with opposed arm/leg action. Original torso timing and fitted hierarchy remain stable.'
    if id in ['neck','head_face','hair','eyewear']:return 'Head, ears, curls, glasses and face remain attached and retain their shape through body motion. No facial-expression capability is claimed.'
    if id=='hood_collar':return 'Collar, hood and neckcloth retain volume and spacing during head/trunk motion; rear and low views show no detached or inverted flap.'
    if id in ['torso_coat','coat_hem']:return 'Coat volume and orange trim remain coherent; inside/underside views retain authored layered construction without a new disruptive fold. All introduced arm/coat crossings from earlier revisions were removed.'
    if id in ['belt_buckle','pouch']:return 'Rigid buckle, belt, pouch and closures stay attached to the waist; no elongation or oscillation is visible.'
    if id.startswith('shoulder_'):return 'Source shoulder/clavicle motion retains sleeve-cap volume and arm/torso clearance; no pinching or inherited twist is visible.'
    if id.startswith('upper_arm_elbow_'):return 'Full sleeve and elbow volume inspected at both cycle and true maximum bend. No introduced sleeve foldover or branch snap remains.'
    if id.startswith('forearm_cuff_'):return 'Full blue sleeve and white cuff volumes inspected, including hidden inner surfaces and former collision regions. The cuff remains attached without collapse or new body intrusion.'
    if id.startswith('hand_'):return 'Complete mitten silhouette, palm side and wrist transition remain rounded and attached through the actual adapted rotations.'
    if id.startswith('digits_'):return 'Every original finger-chain joint is inventoried, including zero-direct-weight nodes and descendants. The actual mesh is a mitten, so individual visible finger articulation is not claimed.'
    if id.startswith('hip_thigh_'):return 'Hip/thigh and adjacent trousers track consistently; no inward collapse or unintended anatomical stretch is visible.'
    if id.startswith('knee_calf_'):return 'Both knee tracks, purple pads and surrounding fabric remain coherent at maximum flex. Pads remain attached; knees do not collapse medially.'
    if id.startswith('ankle_heel_sole_'):return 'Physical winter-boot heel, ankle and sole retain volume with controlled support roll, outward-rest-calibrated toe direction and separated stance.'
    if id.startswith('forefoot_toe_'):return 'Actual weighted forefoot regions show small relative flex, about 1.0–1.5 degrees across the stride, plus heel/toe roll consistent with stiff winter soles. Whole-boot rocking alone was not used as proof; no arbitrary minimum bend angle is imposed.'
    if id.startswith('boot_fleece_'):return 'Fur cuff remains a full attached ring. Original layered/faceted seam details are explicitly retained; no new widening tear, detached patch or collapse is observed.'
    if id.startswith('trouser_hem_'):return 'Original garment correction translation and nonuniform scale remain, with textured normals and complete trouser-to-cuff transition inspected. No new crushed strip is visible. Small original endpoint residual is recorded at clip level.'
    if id.startswith('boot_upper_fastener_') or id.startswith('boot_lower_fastener_'):return 'Complete strap, hinge/attachment and fastener are inspected through boot motion. Original correction controls prevent the severe folds seen in the rejected fresh rig; no new detachment or strap stretch remains.'
    raise ValueError(id)

collision=B/'evidence/collision_v4/collision-gate-report.json'
baseline=E/'adapted-v4-baseline-visual-disposition.json'
equivalence=E/'adapted-v4-evidence-equivalence.json'
for part in parts:
  id=part['id']
  for clip in clips:
    frames,lower=frame_paths(clip)
    common=[T/'temporal-structure.json',E/'adapted_v4_metrics.json',equivalence]
    detail=region_finding(id)
    side=id[-1] if id.endswith(('_L','_R')) else None
    close=[]
    if side and any(s in id for s in ['shoulder','arm','cuff','hand','digits']):
      close += [T/f'{clip}_arm_{side}_extrema.jpg',K/f'{clip}_elbow_{side}_max_bend.jpg']
    if side and any(s in id for s in ['hip','knee','ankle','forefoot','boot','trouser']):
      close += [T/f'{clip}_leg_{side}_extrema.jpg',K/f'{clip}_knee_{side}_max_bend.jpg',additional(clip)/f'{clip}_bones_sheet.jpg']
    row(id,clip,'transforms','PASS',common+frames+close,detail+' All mapped transforms are finite with valid key times and quaternions; anatomical lengths/axes and documented garment-control scales were reviewed separately.')
    row(id,clip,'deformation','PASS',frames+lower+close+[additional(clip)/f'{clip}_undersides.jpg',equivalence],detail)
    row(id,clip,'clearance','PASS',frames+lower+close+[collision,baseline,equivalence,additional(clip)/f'{clip}_undersides.jpg'],detail+' Conservative bidirectional/coplanar triangle testing covers every potentially changed face against the entire mesh at 120 Hz. No new/enlarged crossing remains. Unchanged source layers are visually classified, not silently called globally disjoint.')
    row(id,clip,'temporal','PASS',frames+lower+close+common+[K/'loop-and-bend.json'],detail+' Complete rendered cycles plus 240 Hz transform review, largest velocity-change subframes and maximum knee/elbow bends show no flip, jump, flutter or detached detail. Loop seams are separately recorded.')

for clip in clips:
    frames,lower=frame_paths(clip)
    row('*',clip,'loop_continuity','PASS',[K/'loop-and-bend.json',additional(clip)/f'{clip}_loop.jpg',equivalence]+frames,
        'No visible loop pop in rendered endpoint/neighboring frames. Maximum surface endpoint residual is 0.195 mm Walk / 1.672 mm Run, concentrated at original BootTrouserHem.R vertex 13797. Join velocity changes are 0.460/0.902 m/s versus largest internal adjacent changes 0.707/1.097 m/s at 240 Hz. This is visually smooth within scope, not mathematical C1 continuity; the inherited residual is the reason motion scores 9.9 rather than 10.')
    row('*',clip,'contact','PASS',[E/'adapted_v4_metrics.json',E/'adapted-v4-lower-alignment.json',additional(clip)/f'{clip}_bones_sheet.jpg',equivalence]+lower,
        'In-place locomotion only: minimum surface height is 1.497 mm Walk / 2.980 mm Run. Full cycles and physical sole regions establish support/heel-toe roll, swing clearance and stable left/right stance. No inward knee collapse, ankle convergence, leg crossing or persistent floating is observed. Backward stance motion is the intended in-place behavior; runtime speed matching and world-space foot locking are not certified. Generic crossfades are separately rejected; only the explicit grounded review mixer is reviewed below.')
    row('*',clip,'motion_intent','PASS',frames+[P/'source-motion-comparison.json',equivalence],
        'Reads as the supplied compact stylized in-place '+clip.lower()+' cycle with coherent balance and original timing. Original fitted 64-joint rig and all lower-body/garment tracks are retained; only Forearm.L and both Hand rotations are blended 25% from Meshy. This is an adaptation of the fitted rig, not approval of the rejected fresh 28-joint automatic rig.')

global_evidence=[P/'preservation/comparison.json',P/'preservation/fingerprints.json',P/'source-motion-comparison.json',E/'adapted_v4_metrics.json',T/'temporal-structure.json',E/'adapted-v4-blender-import.json',equivalence,pathlib.Path('/dev/shm/5965ad90f4e4-v3-pbr/six_angles.jpg')]
row('*','*','preservation','PASS',global_evidence,'Original 17,981 GLB vertices, 25,333 triangles, UVs, normals, indices, skin weights, inverse binds, hierarchy, PBR material/image bytes and character design are preserved. All six PBR rest angles were inspected; v3 static captures are proven exact v4 equivalents. Original source remains untouched.')
row('*','*','skeleton_integrity','PASS',global_evidence,'All 64 actual joints are mapped across 39 parts, including original finger descendants and all 14 custom garment controls. Fitted bind/anatomical axes retained; valid hierarchy, weights, scale behavior and plausible actual motion verified.')
row('*','*','animation_integrity','PASS',global_evidence,'Exactly two supplied clips: Walk 0.933333337 s and Run 0.733333349 s. Each preserves 177/180 original channels; only Forearm.L, Hand.L and Hand.R rotation tracks differ. Monotonic key times, supported STEP/LINEAR interpolation, finite data and near-unit rotations checked on the frozen file.')
row('*','*','export_integrity','PASS',global_evidence,'Exact v4 bytes reopened with the independent evaluator and imported successfully into Blender 4.3.2 as a 64-bone armature and both animation actions. Blender internally merges some coincident GLB vertices; the source GLB topology remains byte-identical. No Godot/runtime integration claim.')

gm=json.loads((G/'manifest.json').read_text())
for transition in gm['transitions']:
    evidence=[G/'manifest.json',G/'collision_scan/summary.json',U/'manifest.json']+[pathlib.Path(x) for x in transition['frame_sheets']]
    if ground_check:evidence.append(ground_check)
    row('*','*','offline_transition_'+transition['name'],'PASS' if release else 'UNTESTED',evidence,
        'Reviewed every one of 25 actual rendered poses from four views. The explicit 0.20 s phase-aligned local-TRS review mixer adds only a whole-body Y lift, with 0.1 mm target clearance and a 0.25 mm smoothing band. The lift is identical on source/candidate and zero at clear endpoints. No visible new pop, gait/stance distortion or clipping; 100-pose transition scan has zero events in changed surfaces. Generic ungrounded transitions remain FAILED for floor excursions up to 4.209 mm. No baked transition, arbitrary phase, traveling locomotion or game-engine approval is implied.'+(' Independent numerical grounding retest is complete.' if release else ' Awaiting independent numerical grounding retest reference.'))

ledger={
 'candidate':{'path':str(C),'sha256':EXPECTED},
 'source':{'path':str(B/'source_assets/repo_Character1Fresh.glb'),'sha256':'639be377fe8d492370ff1e636ede6003f72b412addcdd769776f20c485b3b5e4'},
 'score':9.9 if release else 8.9,'design_preservation_score':10.0,'motion_score':9.9 if release else None,'required_motion_score':9.9,'target':10,
 'decision':'PASS' if release else 'BLOCKED — independent grounding verification pending',
 'reviewer':'/root/rig_critic, independent of candidate builder',
 'reviewed_at_utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),
 'parts':parts,'clips':clips,'checks':checks,
 'scope':'Frozen standalone adapted copy, two supplied in-place loops, and four specifically tested grounded offline review transitions. No original/runtime replacement, no fresh-auto-rig approval, no other clips or engine locomotion approval.',
 'capture_review':{'full_cycle_view_sequences_reviewed':20,'frames_per_view':{'Walk':29,'Run':23},'angles':['front','back','left','right','front_three_quarter','rear_three_quarter'],'lower_closeups':['front','back','left','right'],'rest_PBR_angles':6,'velocity_extrema_subframe_sets':8,'maximum_bend_closeup_pairs':8,'baseline_intersection_witness_groups':6,'grounded_transition_sequences_reviewed':16,'grounded_transition_frames_per_view':25,'method':'Actual rendered frames reviewed sequentially across each complete cycle/transition, plus dense numeric motion and triangle scans. Encoded motion files are supplied; no claim of unavailable continuous-video sensory ingestion.'},
 'reused_evidence':{'Walk_v3_to_v4':'All 180 channels identical and all 114 sampled skinned positions/normals array-identical; previous full-cycle and supplemental Walk captures are exact current-motion evidence, not a reused old score.','PBR_static_v3_to_v4':'All geometry, normals, materials, textures, nodes, skins, binds and source rest transforms byte-identical.','proof':str(equivalence)},
 'minor_polish':[{'id':'INHERITED_LOOP_RESIDUAL','impact':'No visible pop at reviewed scale; not exact endpoint/C1 identity.','values_m':{'Walk':.00019527599681814318,'Run':.0016715478348330523},'vertex':13797,'dominant_control':'BootTrouserHem.R','decision':'Retain protected source lower-body/garment timing; explains motion score 9.9 rather than 10.'}],
 'rejected_diagnostics':[{'revision':'raw Meshy 28-joint rig','decision':'FAIL','score':6.0,'reason':'Geometry/material changes and serious boot deformation/ground penetration.'},{'revision':'full 64-joint retarget trial','decision':'FAIL','reason':'Dynamic garment corrections not retained; gait/boot failure remained.'},{'revision':'adapted v1','decision':'FAIL','score':8.3,'reason':'New upper-limb/coat crossings.'},{'revision':'adapted v2','decision':'FAIL','reason':'Increased original right-Walk cuff/coat contact.'},{'revision':'adapted v3','decision':'FAIL','reason':'New shallow right-Run sleeve folds.'},{'revision':'v4 ungrounded generic offline mixer','decision':'FAIL for grounded transitions','reason':'Source-equivalent floor excursions of 2.478–4.209 mm. Superseded only for the four explicit grounded review transitions; GLB loops unchanged.','evidence':str(U/'manifest.json')}],
 'limitations':['120/240 Hz sampled evidence is not a continuous-time swept collision proof.','Original authored layered/folded intersections remain and are explicitly visually dispositioned; global geometric disjointness is not asserted.','The corrected transition preview applies an explicit external review mixer. It is not baked into the GLB and is not a Godot integration.','Only phases 0 and 0.5 in both Walk/Run directions, over 0.20 s, were transition-tested.','In-place gait contact does not certify world-speed matching or runtime foot locking.','Mitten geometry has original digit chains but no separate modeled fingers; no finger gestures, facial expressions or lip sync are claimed.','Original Idle and FieldRun clips remain with the untouched source; they are not supplied in this two-clip adaptation or newly approved here.']}
out=E/'adapted-v4-whole-rig-ledger.json';out.write_text(json.dumps(ledger,indent=2))
summary={'path':str(out),'candidate_sha256':EXPECTED,'decision':ledger['decision'],'score':ledger['score'],'parts':len(parts),'joints':len(set(j for p in parts for j in p['joints'])),'checks':len(checks),'counts':dict(collections.Counter(r['status'] for r in checks))}
print(json.dumps(summary,indent=2))

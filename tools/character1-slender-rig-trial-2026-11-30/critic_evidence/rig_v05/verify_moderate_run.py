"""Independent read-only evaluation of frozen trial float32 keys and sole contact.

Loads the GLB's buffers only. Does not call the motion author's interpolator,
global-transform builder, or skin function. Outputs remain critic evidence.
"""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np
from scipy.spatial.transform import Rotation

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB

OUT = HERE / 'moderate_run_trial_01'
OUT.mkdir(exist_ok=True)
TRIAL = ROOT / 'evidence/rig_v05/moderate_run_fit/trial_01'
MODEL = ROOT / 'local_rig/character1-slender-rig-v05.glb'
SKIN = ROOT / 'evidence/rig_v05/run_posture_fit/combined-virtual-weights.npz'
KEYS = TRIAL / 'motion-keys.npz'
EXPECTED = {
    MODEL: '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838',
    SKIN: 'a136de05702c48414db3670f0602d8cc383acbb7cb43ca12383904de457721d6',
    KEYS: 'a7efbe3a3fa09a6d5411253ae57ae95a9bedfc7db197f5a74283ecb36a3cf920',
}
for path, expected in EXPECTED.items():
    assert hashlib.sha256(path.read_bytes()).hexdigest() == expected, str(path)


class Evaluator:
    def __init__(self, keys_path=None, skin_path=None):
        self.model = GLB(MODEL)
        self.keys = np.load(KEYS if keys_path is None else keys_path)
        self.skin = np.load(SKIN if skin_path is None else skin_path)
        self.nodes = self.model.j['nodes']
        self.jointnodes = np.asarray(self.model.skin['joints'])
        self.names = {n.get('name'): i for i, n in enumerate(self.nodes)}
        self.parents = {c: i for i,n in enumerate(self.nodes) for c in n.get('children', [])}
        self.default_t = np.asarray([n.get('translation',[0,0,0]) for n in self.nodes],float)
        self.default_q = np.asarray([n.get('rotation',[0,0,0,1]) for n in self.nodes],float)
        self.default_s = np.asarray([n.get('scale',[1,1,1]) for n in self.nodes],float)
        self.joints = self.skin['joints'].astype(int)
        self.weights = self.skin['weights'].astype(float)
        self.period = float(self.keys['Run_times'][-1])
        self.travel = self.keys['RunForward_translations'][-1,0].astype(float) - self.keys['RunForward_translations'][0,0].astype(float)

    def world(self, clip, time, wrap=False):
        times = self.keys[clip+'_times'].astype(float)
        cycle = 0
        if wrap:
            cycle = int(np.floor(time/self.period))
            time -= cycle*self.period
        time = np.clip(time, times[0], times[-1])
        k = min(max(0,int(np.searchsorted(times,time,side='right')-1)),len(times)-2)
        f = (time-times[k])/(times[k+1]-times[k])
        qa = self.keys[clip+'_rotations'][k].astype(float)
        qb = self.keys[clip+'_rotations'][k+1].astype(float)
        dot = (qa*qb).sum(1)
        qb[dot < 0] *= -1
        dot = np.clip(np.abs(dot),0,1)
        q = (1-f)*qa+f*qb
        curved = dot < .9995
        angle = np.arccos(dot[curved])
        q[curved] = (np.sin((1-f)*angle)[:,None]*qa[curved]+np.sin(f*angle)[:,None]*qb[curved])/np.sin(angle)[:,None]
        q /= np.linalg.norm(q,axis=1)[:,None]
        tr = (1-f)*self.keys[clip+'_translations'][k].astype(float)+f*self.keys[clip+'_translations'][k+1].astype(float)
        allq,allt = self.default_q.copy(), self.default_t.copy()
        allq[self.jointnodes],allt[self.jointnodes] = q,tr
        local = np.broadcast_to(np.eye(4),(len(self.nodes),4,4)).copy()
        local[:,:3,:3] = Rotation.from_quat(allq).as_matrix()*self.default_s[:,None,:]
        local[:,:3,3] = allt
        for i,n in enumerate(self.nodes):
            if 'matrix' in n:
                assert i not in self.jointnodes
                local[i] = np.asarray(n['matrix']).reshape(4,4).T
        world = np.empty_like(local)
        visited = set()
        def build(i):
            if i not in visited:
                if i in self.parents:
                    build(self.parents[i]); world[i] = world[self.parents[i]]@local[i]
                else: world[i] = local[i]
                visited.add(i)
        for i in range(len(self.nodes)): build(i)
        if wrap and clip == 'RunForward': world[:,:3,3] += cycle*self.travel
        return world

    def posed(self, world, rows=None, joints=None, weights=None):
        if rows is None: rows = np.arange(len(self.model.pos))
        joints = self.joints if joints is None else joints
        weights = self.weights if weights is None else weights
        skin = world[self.jointnodes]@self.model.ibm.astype(float)
        # Apply each influence separately, then sum; independent of the
        # author's blended-matrix implementation.
        p = np.zeros((len(rows),3),float)
        source = self.model.pos[rows].astype(float)
        for influence in range(4):
            matrix = skin[joints[rows,influence]]
            transformed = np.einsum('nij,nj->ni',matrix[:,:3,:3],source)+matrix[:,:3,3]
            p += weights[rows,influence,None]*transformed
        return p


def stats(values):
    a=np.asarray(values)
    return {'minimum':float(a.min()),'maximum':float(a.max()),'median':float(np.median(a))}


def main():
    e = Evaluator(); m = e.model
    floor = -0.9519140124320984
    used = np.unique(m.faces)
    boot = used[m.pos[used,1]<-.60]
    boot_sides = {s: np.flatnonzero(m.pos[boot,0]*sign>0) for s,sign in [('L',1),('R',-1)]}
    sole_sides = {s: np.flatnonzero((m.pos[boot,0]*sign>0)&(m.pos[boot,1]<-.90)) for s,sign in [('L',1),('R',-1)]}
    times = np.linspace(0,e.period,193)
    positions, kinematics, minima = [], [], []
    contact_band = .0002
    for time in times:
        world=e.world('RunForward',time)
        p=e.posed(world,boot); positions.append(p)
        hips,upperchest=[world[e.names[n],:3,3] for n in ['Hips','UpperChest']]
        axis=upperchest-hips
        kr={'time_s':float(time),'hips_height_m':float(hips[1]-floor),'trunk_forward_lean_deg':float(np.degrees(np.arctan2(axis[2],axis[1]))),'sides':{}}
        mr={'time_s':float(time),'sides':{}}
        for side,offset in [('L',0),('R',.5)]:
            hip,knee,ankle=[world[e.names[n+'.'+side],:3,3] for n in ['UpperLeg','LowerLeg','Foot']]
            a,b=hip-knee,ankle-knee
            flex=180.-np.degrees(np.arccos(np.clip(a@b/(np.linalg.norm(a)*np.linalg.norm(b)),-1,1)))
            thigh=knee-hip
            phase=(time/e.period+offset)%1
            kr['sides'][side]={'local_phase':float(phase),'stance':bool(phase<.42),'knee_flexion_deg':float(flex),'thigh_forward_deg':float(np.degrees(np.arctan2(thigh[2],-thigh[1])))}
            ids=sole_sides[side]; pick=ids[np.argmin(p[ids,1])]
            mr['sides'][side]={'minimum_sole_row':int(boot[pick]),'minimum_sole_clearance_m':float(p[pick,1]-floor),'minimum_boot_clearance_m':float(p[boot_sides[side],1].min()-floor),'minimum_sole_position':p[pick].tolist()}
        kinematics.append(kr);minima.append(mr)
    positions=np.asarray(positions)
    summaries={}
    contact_records={}
    for side,offset in [('L',0),('R',.5)]:
        sidek=[r['sides'][side] for r in kinematics]
        phase=np.array([r['local_phase'] for r in sidek])
        stance=phase<.42;stance[-1]=False
        swing=~stance;swing[-1]=False
        flex=np.array([r['knee_flexion_deg'] for r in sidek])
        summaries[side]={'stance_knee_flexion_deg':stats(flex[stance]),'swing_knee_flexion_deg':stats(flex[swing]),'thigh_forward_deg':stats([r['thigh_forward_deg'] for r in sidek]),'boot_clearance_m':stats([r['sides'][side]['minimum_boot_clearance_m'] for r in minima])}
        ids=sole_sides[side]
        toeoff=stance&(phase>=.42*.60)
        inds=np.flatnonzero(toeoff)
        sole=positions[:,ids]
        within=(sole[:,:,1]-sole[:,:,1].min(1)[:,None])<=contact_band
        segments=[]
        # Fixed material vertices while they remain in the actual lowest band.
        for j,bootindex in enumerate(ids):
            active=toeoff&within[:,j]
            seq=np.flatnonzero(active)
            if not len(seq): continue
            for group in np.split(seq,np.flatnonzero(np.diff(seq)>1)+1):
                if len(group)<2:continue
                pts=positions[group,bootindex]
                velocity=np.linalg.norm(np.diff(pts[:,[0,2]],axis=0),axis=1)/np.diff(times[group])
                segments.append({'row':int(boot[bootindex]),'times_s':[float(times[group[0]]),float(times[group[-1]])],'sample_count':len(group),'horizontal_displacement_from_first_m':float(np.linalg.norm(pts[:,[0,2]]-pts[0,[0,2]],axis=1).max()),'horizontal_bbox_diagonal_m':float(np.linalg.norm(np.ptp(pts[:,[0,2]],axis=0))),'maximum_material_horizontal_speed_m_s':float(velocity.max()),'height_above_floor_m':stats(pts[:,1]-floor)})
        samples=[]
        h=1/1920
        for index in inds:
            p=positions[index];pick=ids[np.argmin(p[ids,1])]
            row=int(boot[pick]); at=float(times[index])
            pm=e.posed(e.world('RunForward',at-h,wrap=True),np.array([row]))[0]
            pp=e.posed(e.world('RunForward',at+h,wrap=True),np.array([row]))[0]
            vel=(pp-pm)/(2*h)
            samples.append({'time_s':at,'lowest_material_row':row,'height_m':float(p[pick,1]-floor),'horizontal_velocity_m_s':float(np.linalg.norm(vel[[0,2]])),'world_velocity_m_s':vel.tolist()})
        contact_records[side]={'toeoff_samples':samples,'persistent_low_band_segments':segments,'summary':{'toeoff_minimum_row_unique':sorted(set(r['lowest_material_row'] for r in samples)),'maximum_actual_lowest_material_horizontal_speed_m_s':max(r['horizontal_velocity_m_s'] for r in samples),'maximum_persistent_band_horizontal_displacement_m':max(r['horizontal_displacement_from_first_m'] for r in segments),'maximum_persistent_band_bbox_diagonal_m':max(r['horizontal_bbox_diagonal_m'] for r in segments)}}
    # Independent reproduction of declared fixed anchors, retaining their
    # actual height so an airborne pure-Toe anchor cannot masquerade as contact.
    reference=json.loads((TRIAL/'forward-contact-tracking.json').read_text())
    anchor_checks=[]
    for group in reference['groups']:
        ts=np.linspace(group['time_range_s'][0],group['time_range_s'][1],group['samples'])
        rows=np.asarray(group['source_rows'])
        seq=np.array([e.posed(e.world('RunForward',t),rows) for t in ts])
        distance=np.linalg.norm(seq[:,:,[0,2]]-seq[0][:,[0,2]][None,:,:],axis=-1)
        anchor_checks.append({'side':group['side'],'role':group['role'],'rows':rows.tolist(),'sample_count':len(ts),'maximum_horizontal_displacement_from_first_m':float(distance.max()),'height_above_floor_m':stats(seq[:,:,1]-floor)})
    # Check static conventions independently against GLB's rest transform.
    rest_world=e.world('Run',0)
    endpoint_run=e.posed(e.world('Run',e.period),used)
    initial_run=e.posed(e.world('Run',0),used)
    endpoint_forward=e.posed(e.world('RunForward',e.period),used)
    initial_forward=e.posed(e.world('RunForward',0),used)
    cycle_pose_error=float(np.linalg.norm(endpoint_run-initial_run,axis=1).max())
    forward_cycle_error=float(np.linalg.norm(endpoint_forward-initial_forward-e.travel,axis=1).max())
    parity=[]
    for time in [0,.2,.4,.6,.8]:
        a=e.posed(e.world('Run',time),used)
        b=e.posed(e.world('RunForward',time),used)
        expected=e.world('RunForward',time)[e.names['Root'],:3,3]-e.world('Run',time)[e.names['Root'],:3,3]
        parity.append({'time_s':time,'max_forward_minus_inplace_uniform_translation_residual_m':float(np.max(np.abs(b-a-expected)))})
    report={'status':'INDEPENDENT_KINEMATIC_AND_CONTACT_DIAGNOSTIC_NOT_WHOLE_RIG_APPROVAL','hashes':{str(p.relative_to(ROOT)):h for p,h in EXPECTED.items()},'evaluation':'Independent float64 shortest-arc quaternion interpolation, GLB local hierarchy accumulation and per-influence skinning. No author pose/interpolation function used. Original float32 keys and skin weights are unchanged.','period_s':e.period,'samples':len(times),'sample_rate_hz':(len(times)-1)/e.period,'floor_y_m':floor,'forward_travel_m':e.travel.tolist(),'forward_speed_m_s':float(e.travel[2]/e.period),'hips_height_m':stats([r['hips_height_m'] for r in kinematics]),'trunk_forward_lean_deg':stats([r['trunk_forward_lean_deg'] for r in kinematics]),'sides':summaries,'loop_endpoint_max_surface_error_m':cycle_pose_error,'forward_loop_endpoint_max_surface_error_after_travel_m':forward_cycle_error,'forward_inplace_parity':parity,'fixed_anchor_checks':anchor_checks,'contact_band_m_above_actual_minimum':contact_band,'contact_interpretation':'Contact handoff is permitted. Each reported segment tracks the SAME material row while it remains in the lowest 0.2 mm sole band; velocity evaluates that actual row, not changing minima. Pure-Toe anchors above the band are diagnostic only. This is sampled geometric contact, not an engine or friction simulation.','contact':contact_records}
    (OUT/'independent-kinematics-contact.json').write_text(json.dumps(report,indent=2)+'\n')
    (OUT/'sampled-joints-and-sole-minima.json').write_text(json.dumps({'kinematics':kinematics,'sole_minima':minima},indent=2)+'\n')
    np.savez_compressed(OUT/'sampled-boot-positions.npz',times=times,rows=boot,positions=positions)
    print(json.dumps({k:v for k,v in report.items() if k not in ['contact','fixed_anchor_checks']},indent=2))
    print(json.dumps({'actual_contact':{s:v['summary'] for s,v in contact_records.items()},'fixed_anchors':anchor_checks},indent=2))


if __name__=='__main__':main()

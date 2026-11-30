#!/usr/bin/env python3
"""Causal PIP volume controls on exact, frozen functional hand poses.

The source mesh, all existing joint definitions and all joint animation stay
immutable. Pure spherical interpolation is a causal control; named half-angle
leaf helpers are the exportable proposal. Every affected hand face is scanned
against the entire mesh. Existing events remain in the reports.
"""
from pathlib import Path
import argparse
import copy
import hashlib
import json
import os
import sys
import time
import numpy as np
from scipy.spatial.transform import Rotation

from fit_thumb_motion import ROOT, Trial, sha
from fit_digit_longitudinal import finite_face_normal_witness, finite_context_checks
from classify_thumb_trial_contacts import Context
sys.path.insert(0, str(ROOT/'pipeline_tools'))
import triangle_collision as C
import render_glb as renderer

DEFAULT_CHAINS = ['Middle.L', 'Ring.L', 'Index.R', 'Middle.R']
WITNESSES = [[116717, 118352], [116718, 118359], [113640, 115422],
             [95219, 97005], [97588, 98197]]
SOURCE = ROOT/'local_rig/character1-slender-rig-v05.glb'
SEMANTICS = ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
RIG = ROOT/'local_rig/repaired_rig_v03_correctives/rig.json'
BRANCH = ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
FIST = ROOT/'evidence/rig_v05/functional_thumb_opposition/relaxed_fist_exposed_surface/both_hands_virtual_endpoint.npz'


def write(path, data):
    Path(path).write_text(json.dumps(data, indent=2, allow_nan=False)+'\n')


def dense_weights(ji, ww, count):
    dense = np.zeros((len(ji), count), np.float64)
    np.add.at(dense, (np.arange(len(ji))[:, None], ji), ww)
    return dense


def skin(model, ji, ww, mats):
    blend = np.einsum('vk,vkij->vij', ww, mats[ji])
    pos = np.einsum('vij,vj->vi', blend[:, :3, :3], model.pos)+blend[:, :3, 3]
    norm = np.einsum('vij,vj->vi', blend[:, :3, :3], model.norm)
    norm /= np.maximum(np.linalg.norm(norm, axis=1, keepdims=True), 1e-20)
    return pos, norm


class HandSkin:
    def __init__(self, folder):
        self.folder = Path(folder)
        self.contract_path = self.folder/'helper_contract.json'
        self.weight_path = self.folder/'hand_weights_overlay.npz'
        self.contract = json.loads(self.contract_path.read_text())
        assert sha(self.weight_path) == self.contract['weightsSha256']
        self.trial = Trial(SOURCE, BRANCH, SEMANTICS)
        self.model = self.trial.model
        self.context = Context(self.trial)
        self.rig = json.loads(RIG.read_text())
        self.rest = {x['name']: np.array(x['rest_translation'], float) for x in self.rig['joints']}
        with np.load(self.weight_path, allow_pickle=False) as z:
            self.ji = z['joints'].astype(np.uint16)
            self.ww = z['weights'].copy()
            self.names = z['joint_names'].tolist()
            self.mask = z['accessor_row_mask'].astype(bool)
            assert np.array_equal(z['selected_positions'], self.model.pos[self.mask])
            assert np.array_equal(z['selected_rows'], np.flatnonzero(self.mask))
            self.proof_arrays = {k: z[k].copy() for k in z.files if k.startswith('right_ring_total_')}
        self.ids = {n: i for i, n in enumerate(self.names)}
        self.node_ids = {n['name']: i for i, n in enumerate(self.model.j['nodes']) if 'name' in n}
        self.base_names = [self.model.j['nodes'][j]['name'] for j in self.model.skin['joints']]
        assert self.names[:len(self.base_names)] == self.base_names
        self.added = copy.deepcopy(self.contract['added_joints'])
        self.transforms = copy.deepcopy(self.contract['transforms'])
        self.ibm = np.zeros((len(self.names), 4, 4), float)
        self.ibm[:len(self.base_names)] = self.model.ibm
        for item in self.added:
            name = item['name']
            transform = next(x for x in self.transforms if x['target'] == name)
            pivot = np.array(item['rest_translation'], float)
            assert np.linalg.norm(pivot-self.rest[transform['anchor']]) < 1e-10, name
            assert item['rest_rotation'] == [0, 0, 0, 1] and item['rest_scale'] == [1, 1, 1]
            ibm = np.eye(4); ibm[:3, 3] = -pivot
            self.ibm[self.ids[name]] = ibm
        self.dense = dense_weights(self.ji, self.ww, len(self.names))
        assert (self.dense > 0).sum(1).max() <= 4
        self.context.joint_names = self.names
        self.model.joints, self.model.weights = self.ji.astype(np.int64), self.ww

    def matrices(self, world, names=None, transforms=None, ibm=None):
        names = self.names if names is None else names
        transforms = self.transforms if transforms is None else transforms
        ibm = self.ibm if ibm is None else ibm
        ids = {n: i for i, n in enumerate(names)}
        mats = np.zeros((len(names), 4, 4), float)
        mats[:len(self.base_names)] = world[self.model.skin['joints']]@self.model.ibm
        for item in transforms:
            first, last, anchor = [self.node_ids[item[k]] for k in ['first', 'last', 'anchor']]
            a = Rotation.from_matrix(world[first, :3, :3])
            b = Rotation.from_matrix(world[last, :3, :3])
            helper = np.eye(4)
            helper[:3, :3] = (a*Rotation.from_rotvec((a.inv()*b).as_rotvec()*item['fraction'])).as_matrix()
            helper[:3, 3] = world[anchor, :3, 3]
            mats[ids[item['target']]] = helper@ibm[ids[item['target']]]
        return mats

    def midpoint(self, chains):
        names = self.names.copy(); added = copy.deepcopy(self.added)
        transforms = copy.deepcopy(self.transforms); ibm = list(self.ibm)
        d = np.pad(self.dense, ((0, 0), (0, len(chains))))
        changes = []; selected_columns = []
        for chain in chains:
            digit, side = chain.split('.')
            first_name, last_name = digit+'1.'+side, digit+'2.'+side
            first, last = self.ids[first_name], self.ids[last_name]
            u, v = d[:, first].copy(), d[:, last].copy()
            m = np.minimum(u, v); helper = len(names)
            name = digit+'PIPMid.'+side; names.append(name)
            d[:, first] = u-m; d[:, last] = v-m; d[:, helper] = 2*m
            pivot = self.rest[last_name]
            added.append({'name': name, 'parent': last_name, 'rest_translation': pivot.tolist(),
                          'rest_rotation': [0, 0, 0, 1], 'rest_scale': [1, 1, 1]})
            transforms.append({'target': name, 'first': first_name, 'last': last_name,
                               'anchor': last_name, 'fraction': .5})
            helper_ibm = np.eye(4); helper_ibm[:3, 3] = -pivot; ibm.append(helper_ibm)
            changes.append({'chain': chain, 'changed_rows': int((m > 0).sum()),
                            'first': first_name, 'last': last_name, 'helper': name})
            selected_columns.extend([first, last])
        count = (d > 0).sum(1)
        assert count.max() <= 4, 'No positive influence may be discarded.'
        before = np.pad(self.dense, ((0, 0), (0, len(chains))))
        changed = np.any(d != before, axis=1)
        ji = np.argsort(d, axis=1)[:, -4:][:, ::-1].astype(np.uint16)
        ww = np.take_along_axis(d, ji, axis=1).astype(np.float32)
        ji[~changed] = self.ji[~changed]; ww[~changed] = self.ww[~changed]
        actual = dense_weights(ji, ww, len(names))
        other = sorted(set(range(len(self.names)))-set(selected_columns))
        assert np.array_equal(actual[:, other], self.dense[:, other])
        assert not changed[~self.mask].any()
        assert np.array_equal(ji[~self.mask], self.ji[~self.mask])
        assert np.array_equal(ww[~self.mask], self.ww[~self.mask])
        metrics = {'maximum_influences': int(count.max()), 'discarded_positive_mass': 0.,
                   'changed_rows': int(changed.sum()), 'changes': changes,
                   'maximum_row_sum_error': float(np.abs(actual.sum(1)-1).max()),
                   'maximum_float32_partition_error': float(np.abs(actual.sum(1)-before.sum(1)).max()),
                   'unaffected_dense_columns_exact': True, 'outside_hand_packed_rows_exact': True,
                   'source_geometry_and_all_existing_joint_trs_unchanged': True}
        return {'names': names, 'ji': ji, 'ww': ww, 'added': added, 'transforms': transforms,
                'ibm': np.asarray(ibm), 'changed': changed, 'metrics': metrics}

    def pure(self, world, chains):
        mats = self.matrices(world)
        p, n = skin(self.model, self.ji, self.ww, mats)
        normal_blend = np.einsum('vk,vkij->vij', self.ww, mats[self.ji])
        n = np.einsum('vij,vj->vi', normal_blend[:, :3, :3], self.model.norm)
        mechanics = []
        for chain in chains:
            digit, side = chain.split('.')
            first_name, last_name = digit+'1.'+side, digit+'2.'+side
            first, last = self.ids[first_name], self.ids[last_name]
            u, v = self.dense[:, first], self.dense[:, last]
            mass = u+v; rows = np.flatnonzero((u > 0)&(v > 0)); f = v[rows]/mass[rows]
            a, b = [Rotation.from_matrix(mats[i, :3, :3]) for i in [first, last]]
            rr = a*Rotation.from_rotvec((a.inv()*b).as_rotvec()*f[:, None])
            center = self.rest[last_name]
            ca = mats[first, :3, :3]@center+mats[first, :3, 3]
            cb = mats[last, :3, :3]@center+mats[last, :3, 3]
            pp = self.model.pos[rows].astype(float); nn = self.model.norm[rows].astype(float)
            p[rows] += mass[rows, None]*((1-f[:, None])*ca+f[:, None]*cb+rr.apply(pp-center))
            n[rows] += mass[rows, None]*rr.apply(nn)
            for index, weight in [(first, u), (last, v)]:
                p[rows] -= weight[rows, None]*(pp@mats[index, :3, :3].T+mats[index, :3, 3])
                n[rows] -= weight[rows, None]*(nn@mats[index, :3, :3].T)
            mechanics.append({'chain': chain, 'mixed_rows': len(rows),
                              'angle_radians': float((a.inv()*b).magnitude()),
                              'pivot_endpoint_residual_m': float(np.linalg.norm(ca-cb))})
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-20)
        return p, n, mechanics

    def export(self, proposal, folder):
        folder.mkdir(parents=True, exist_ok=True)
        p = folder/'hand_weights_overlay.npz'
        contract = copy.deepcopy(self.contract)
        proof_arrays = {k: v.copy() for k, v in self.proof_arrays.items()}
        ring_profile = contract.get('right_ring_profile')
        if ring_profile:
            ring_names = list(ring_profile['chain_mass_joint_names'])
            ring_names.extend(x for x in proposal['names'][len(self.names):]
                              if x.startswith('Ring') and x.endswith('.R'))
            ring_ids = [proposal['names'].index(x) for x in ring_names]
            final_dense = dense_weights(proposal['ji'], proposal['ww'], len(proposal['names']))
            ring_total = final_dense[:, ring_ids].sum(1)
            proof_key = ring_profile['chain_total_proof']['after_helpers_key']
            proof_arrays[proof_key] = ring_total
            partition_key = ring_profile['chain_total_proof']['after_partition_key']
            assert np.max(np.abs(ring_total-proof_arrays[partition_key])) < 1e-7
            ring_profile['chain_mass_joint_names'] = ring_names
            ring_profile['chain_total_proof']['array_sha256'][proof_key] = hashlib.sha256(ring_total.tobytes()).hexdigest()
            ring_profile['chain_total_proof']['maximum_helper_rounding_residual'] = float(np.max(np.abs(ring_total-proof_arrays[partition_key])))
        np.savez_compressed(p, joints=proposal['ji'], weights=proposal['ww'],
                            joint_names=np.array(proposal['names']), accessor_row_mask=self.mask,
                            selected_rows=np.flatnonzero(self.mask),
                            selected_joints=proposal['ji'][self.mask],
                            selected_weights=proposal['ww'][self.mask],
                            selected_positions=self.model.pos[self.mask], **proof_arrays)
        contract.update(status='PIP_VOLUME_PROPOSAL_NOT_WHOLE_HAND_APPROVAL',
                        added_joints=proposal['added'], transforms=proposal['transforms'],
                        weightsSha256=sha(p), pipVolumeMetrics=proposal['metrics'],
                        priorHandContractSha256=sha(self.contract_path),
                        priorHandWeightsSha256=sha(self.weight_path),
                        pipVolumeRule='For each declared same-digit PIP pair u,v, m=min(u,v): first=u-m, last=v-m, half-angle helper=2m. All other columns exact; no truncation or renormalization.',
                        geometryBasisSha256='fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929',
                        allSourcePositionRowsSha256=hashlib.sha256(self.model.pos.tobytes()).hexdigest(),
                        selectedPositionRowsSha256=hashlib.sha256(self.model.pos[self.mask].tobytes()).hexdigest())
        write(folder/'helper_contract.json', contract)
        return contract


def inspect(study, label, p, n, ji, ww, names, folder, selected_rows, context_all=False):
    study.model.joints, study.model.weights = ji.astype(np.int64), ww
    study.context.joint_names = names
    start = time.monotonic()
    events, stats = C.scan(p, study.model.faces, study.trial.affected)
    selected_faces = selected_rows[study.model.faces].any(1)
    selected_events = [e for e in events.values() if selected_faces[e['face_a']] or selected_faces[e['face_b']]]
    target, target_stats = C.narrow(p, study.model.faces, np.array(WITNESSES, np.int64), study.trial.affected)
    physical = []
    for e in (events.values() if context_all else selected_events):
        item = study.context.event(e, p)
        a, b = p[study.model.faces[[e['face_a'], e['face_b']]]].astype(float)
        item['finite_projection_context'] = {'a_to_b': finite_face_normal_witness(a, b),
                                             'b_to_a': finite_face_normal_witness(b, a)}
        physical.append(item)
    archive = folder/(label+'.npz')
    np.savez_compressed(archive, positions=p, normals=n)
    result = {'case': label, 'event_count': len(events), 'changed_pip_event_count': len(selected_events),
              'events': list(events.values()), 'physical_context': physical,
              'statistics': stats, 'fixed_witness_pairs_tested': WITNESSES,
              'fixed_witness_events': list(target.values()), 'fixed_witness_statistics': target_stats,
              'hand_edge_strain': study.trial.strain(p), 'elapsed_seconds': time.monotonic()-start,
              'pose_archive': str(archive.relative_to(ROOT)), 'pose_sha256': sha(archive)}
    write(folder/(label+'-report.json'), result)
    print(json.dumps({k: result[k] for k in ['case', 'event_count', 'changed_pip_event_count', 'elapsed_seconds']}), flush=True)
    return result


def render_cases(study, folder, labels):
    os.environ['RIG_CRITIC_RASTER_LIBRARY'] = str(ROOT/'pipeline_tools/source_identity_raster.so')
    out = folder/'renders'; out.mkdir(exist_ok=True)
    captures = []; grouped = {}
    for label in labels:
        archive = folder/(label+'.npz')
        with np.load(archive) as z: p, n = z['positions'].copy(), z['normals'].copy()
        study.model.pose = lambda *args, p=p, n=n: (p, n)
        for side, sign in [('L', 1), ('R', -1)]:
            paths = []
            for name, angle, elevation in [('palmar', 0, -65), ('dorsal', 0, 65),
                                           ('web_oblique', sign*35, -20), ('edge', 0, 0)]:
                path = out/f'{label}_{side}_{name}.png'
                center = np.array([sign*.744, .412, -.025])
                renderer.render(study.model, path, angle=angle, elevation=elevation,
                                center=center, span=.225, size=(1000, 1000),
                                caption=f'{label} / {side} / {name} / exact virtual pose')
                paths.append(path)
                captures.append({'path': str(path.relative_to(ROOT)), 'sha256': sha(path),
                                 'pose_sha256': sha(archive), 'angle': angle, 'elevation': elevation,
                                 'center_m': center.tolist(), 'span_m': .225})
            grouped[(label, side)] = paths
            renderer.sheet(paths, out/f'{label}_{side}.jpg', columns=4, thumb=(600, 600))
    for side in ['L', 'R']:
        paths = [p for label in labels for p in grouped[(label, side)]]
        renderer.sheet(paths, out/f'comparison_{side}.jpg', columns=4, thumb=(600, 600))
    write(out/'manifest.json', {'status': 'ACTUAL_PROPOSAL_RENDERS_REQUIRING_INDEPENDENT_REVIEW',
                               'captures': captures, 'renderer_sha256': sha(Path(renderer.__file__))})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--chains', nargs='+', default=DEFAULT_CHAINS)
    parser.add_argument('--render', action='store_true')
    args = parser.parse_args()
    out = args.out.resolve(); out.mkdir(parents=True, exist_ok=True)
    if (out/'report.json').exists() or (out/'report.partial.json').exists():
        raise FileExistsError(out)
    finite_context_checks()
    study = HandSkin(args.input.resolve())
    inputs = {str(p.relative_to(ROOT)): sha(p) for p in
              [SOURCE, RIG, SEMANTICS, FIST, study.weight_path, study.contract_path]}
    with np.load(FIST) as z:
        world = z['global_matrices'].copy()
        posed_trs = [z[k].copy() for k in ['translation', 'rotation', 'scale']]
    old_trs = study.trial.mixer.sample_local('HandRanges', 2.7)
    finger_nodes = [study.node_ids[f'{digit}{k}.{side}'] for side in ['L', 'R']
                    for digit in ['Index', 'Middle', 'Ring', 'Little'] for k in [1, 2, 3]]
    assert all(np.array_equal(a[finger_nodes], b[finger_nodes]) for a, b in zip(posed_trs, old_trs))
    proposal = study.midpoint(args.chains)
    study.export(proposal, out/'half_angle')
    mats = study.matrices(world)
    base_p, base_n = skin(study.model, study.ji, study.ww, mats)
    pure_p, pure_n, mechanics = study.pure(world, args.chains)
    mid_mats = study.matrices(world, proposal['names'], proposal['transforms'], proposal['ibm'])
    mid_p, mid_n = skin(study.model, proposal['ji'], proposal['ww'], mid_mats)
    rows = []
    for label, p, n, ji, ww, names in [
        ('baseline_fist', base_p, base_n, study.ji, study.ww, study.names),
        ('pure_spherical_fist', pure_p, pure_n, study.ji, study.ww, study.names),
        ('half_angle_fist', mid_p, mid_n, proposal['ji'], proposal['ww'], proposal['names'])]:
        rows.append(inspect(study, label, p, n, ji, ww, names, out, proposal['changed'], context_all=True))
        write(out/'report.partial.json', {'status': 'CAUSAL_CONTROL_IN_PROGRESS_NOT_APPROVED', 'cases': rows})
    before = {(e['face_a'], e['face_b']) for e in rows[0]['events']}
    for row in rows[1:]:
        after = {(e['face_a'], e['face_b']) for e in row['events']}
        row['new_pair_ids_vs_baseline'] = [list(x) for x in sorted(after-before)]
        row['removed_pair_ids_vs_baseline'] = [list(x) for x in sorted(before-after)]
    if args.render:
        render_cases(study, out, ['baseline_fist', 'half_angle_fist'])
    report = {'status': 'BOUNDED_PIP_CONTROL_COMPLETE_NOT_FULL_HAND_APPROVAL',
              'input_sha256': inputs, 'code_sha256': sha(__file__), 'collision_module_sha256': sha(Path(C.__file__)),
              'selected_chains': args.chains, 'same_original_four_finger_closure_trs': True,
              'scope': 'One exact thumb-over-fist endpoint; complete affected hand surfaces against the whole mesh. Pure spherical control is not exported. Events retained with finite projection and source topology context.',
              'geometry_face_count': len(study.model.faces), 'affected_face_count': int(study.trial.affected.sum()),
              'pure_rotation_mechanics': mechanics, 'half_angle_metrics': proposal['metrics'], 'cases': rows,
              'input_hashes_unchanged': inputs == {p: sha(ROOT/p) for p in inputs}}
    assert report['input_hashes_unchanged']
    write(out/'report.json', report)


if __name__ == '__main__':
    main()

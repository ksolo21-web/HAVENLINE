#!/usr/bin/env python3
"""Negative provenance checks for the selected fractional MCP hand input.

These source-row fixtures test integration guards only. They neither export a
character nor claim that mechanically valid deformation is visually approved.
"""
from pathlib import Path
import copy
import json
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'local_rig'))
import build_combined_candidate as B

OUT = ROOT / 'evidence/combined_builder_mcp_contract/v01/mcp_policy'
HAND = ROOT / 'evidence/rig_v05/functional_thumb_opposition/integration_hand_mcp_v03'


def desc(path):
    return {'path': str(path.relative_to(ROOT)), 'sha256': B.sha(path)}


def main():
    OUT.mkdir(parents=True, exist_ok=False)
    weights = HAND / 'hand_weights_overlay.npz'
    contract_path = HAND / 'helper_contract.json'
    assert B.sha(weights) == '8f26bbd659c5d36675b7f27ec0c3776a03e498c56efa075fbfe2cda41ebeb2d3'
    assert B.sha(contract_path) == '93c5f0bbb4233ba6ce2e0a2723af5a2ed558503082017d4948475e3e683e6fee'
    with np.load(weights, allow_pickle=False) as z:
        arrays = {k: v.copy() for k, v in z.items()}
    contract = B.load_json(contract_path)
    model = B.GLB(ROOT / 'local_rig/hand_repair_candidate_v02.glb')
    names = list(map(str, arrays['joint_names']))
    j, w = arrays['joints'], arrays['weights']
    allowed = B.hand_domain(ROOT / 'evidence/hand_weights/v02c/ownership.npz', model)
    landmarks = desc(ROOT / 'evidence/anatomy_fit/hand-landmarks-and-webs.json')
    selection = {'right_ring_partition': {'mode': 'already_applied_by_hand_overlay', 'landmarks': landmarks}}
    hand = {'weights': desc(weights), 'helper_contract': desc(contract_path), '_loaded_contract': contract}
    frozen = {str(p.relative_to(ROOT)): B.sha(p) for p in [weights, contract_path, ROOT / 'local_rig/hand_repair_candidate_v02.glb']}
    checks = []

    def check(name, spec=None, rules=None, config=None, error=None):
        spec = copy.deepcopy(hand) if spec is None else spec
        rules = copy.deepcopy(contract['transforms']) if rules is None else rules
        config = copy.deepcopy(selection) if config is None else config
        inputs = B.Inputs()
        before_j, before_w = j.copy(), w.copy()
        try:
            oj, ow, report = B.ring_policy(config, j, w, names, model.pos, allowed, spec, rules, inputs)
        except ValueError as exc:
            if error is None or error not in str(exc):
                raise
            assert np.array_equal(j, before_j) and np.array_equal(w, before_w)
            checks.append({'case': name, 'passed': True, 'expected_rejection': str(exc)})
            return
        if error is not None:
            raise AssertionError('Required rejection did not occur: ' + name)
        inputs.unchanged()
        assert np.array_equal(oj, before_j) and np.array_equal(ow, before_w)
        checks.append({'case': name, 'passed': True, 'report': report})

    def altered_archive(name, key, mutate, rehash=True):
        altered = {k: v.copy() for k, v in arrays.items()}
        mutate(altered[key])
        path = OUT / (name + '.npz')
        np.savez_compressed(path, **altered)
        spec = copy.deepcopy(hand)
        spec['weights'] = desc(path)
        if rehash:
            spec['_loaded_contract']['right_ring_profile']['chain_total_proof']['array_sha256'][key] = B.array_sha(altered[key])
        return spec

    check('real118joint_fractional_mcp_retained')
    missing = copy.deepcopy(hand)
    missing['_loaded_contract']['right_ring_profile'].pop('chain_mass_joint_coefficients')
    check('mixed_helper_requires_explicit_coefficient', spec=missing, error='Mixed Ring helpers need explicit')
    wrong = copy.deepcopy(hand)
    wrong['_loaded_contract']['right_ring_profile']['chain_mass_joint_coefficients']['RingMCPMid.R'] = 1.0
    check('whole_helper_mass_is_not_ring_mass', spec=wrong, error='disagrees with actual fractional helper drivers')
    rules = copy.deepcopy(contract['transforms'])
    next(r for r in rules if r['target'] == 'RingMCPMid.R')['fraction'] = .6
    check('changed_actual_driver_invalidates_old_coefficient', rules=rules, error='disagrees with actual fractional helper drivers')
    total_key = contract['right_ring_profile']['chain_total_proof']['after_helpers_key']
    row = int(np.argmax(arrays[total_key]))
    false_total = altered_archive('false-final-total', total_key, lambda a: a.__setitem__(row, a[row] + .001))
    check('rehashed_false_final_total_rejected', spec=false_total, error='does not match actual overlaid packed weights')
    scale_key = contract['right_ring_profile']['chain_total_proof']['post_partition_scale_key']
    scale_row = int(np.flatnonzero((arrays[scale_key] > .1) & (arrays[scale_key] < .9))[0])
    bad_hash = altered_archive('unhashed-scale-change', scale_key, lambda a: a.__setitem__(scale_row, a[scale_row] + .01), rehash=False)
    check('scale_array_hash_is_enforced', spec=bad_hash, error='activation proof hash mismatch')
    false_scale = altered_archive('rehashed-scale-change', scale_key, lambda a: a.__setitem__(scale_row, a[scale_row] + .01))
    check('rehashed_scale_must_match_actual_activation', spec=false_scale, error='scale differs from the actual proximal activation input')
    activated_key = contract['right_ring_profile']['chain_total_proof']['after_activation_key']
    false_activated = altered_archive('rehashed-pre-mcp-total', activated_key, lambda a: a.__setitem__(row, a[row] + .001))
    check('rehashed_pre_mcp_proof_must_match_packed_input', spec=false_activated, error='differs from actual pre-MCP packed sums')
    missing_pair = copy.deepcopy(hand)
    missing_pair['_loaded_contract']['right_ring_profile']['chain_total_proof'].pop('after_activation_key')
    check('activation_proof_cannot_be_partial', spec=missing_pair, error='needs both scale and actual pre-helper total')
    missing_source = copy.deepcopy(hand)
    missing_source['_loaded_contract']['right_ring_profile'].pop('post_partition_activation')
    check('activation_requires_actual_source_input', spec=missing_source, error='requires its exact pre-MCP weight input')
    check('repartition_after_mcp_is_prohibited', config={'right_ring_partition': {'mode': 'apply_040_024', 'landmarks': landmarks}}, error='double application prohibited')
    no_claim = copy.deepcopy(hand)
    no_claim['_loaded_contract'].pop('right_ring_profile')
    no_claim['_loaded_contract'].pop('right_ring_partition', None)
    check('live_driver_guard_survives_removed_claim', spec=no_claim, config={'right_ring_partition': {'mode': 'apply_040_024', 'landmarks': landmarks}}, error='live Ring-derived helper mass')

    # A nested mixed helper must preserve its true ancestry, not its spelling.
    graph_names = ['Hand.R', 'Ring1.R', 'Ring2.R', 'Ring3.R', 'Mixed', 'Nested', 'Pure']
    graph = [
        {'target': 'Mixed', 'first': 'Hand.R', 'last': 'Ring1.R', 'fraction': .5},
        {'target': 'Nested', 'first': 'Hand.R', 'last': 'Mixed', 'fraction': .25},
        {'target': 'Pure', 'first': 'Ring1.R', 'last': 'Ring2.R', 'fraction': .3},
    ]
    coefficients = B.ring_helper_coefficients(graph, graph_names)
    assert coefficients['Mixed'] == .5 and coefficients['Nested'] == .125 and coefficients['Pure'] == 1.
    checks.append({'case': 'recursive_driver_ancestry', 'passed': True, 'expected': {'Mixed': .5, 'Nested': .125, 'Pure': 1.}})
    for label, invalid, message in [
        ('cyclic_driver_graph_rejected', [{'target': 'Mixed', 'first': 'Nested', 'last': 'Ring1.R', 'fraction': .5}, {'target': 'Nested', 'first': 'Mixed', 'last': 'Ring2.R', 'fraction': .5}], 'Cyclic helper'),
        ('unknown_driver_rejected', [{'target': 'Mixed', 'first': 'Missing', 'last': 'Ring1.R', 'fraction': .5}], 'Unknown driver'),
        ('duplicate_helper_target_rejected', graph + [graph[0]], 'Duplicate helper'),
    ]:
        try:
            B.ring_helper_coefficients(invalid, graph_names)
        except ValueError as exc:
            assert message in str(exc)
            checks.append({'case': label, 'passed': True, 'expected_rejection': str(exc)})
        else:
            raise AssertionError('Required graph rejection did not occur: ' + label)
    assert frozen == {p: B.sha(ROOT / p) for p in frozen}
    report = {'status': 'MCP_RING_PROVENANCE_FIXTURES_PASS_NOT_RIG_APPROVAL', 'check_count': len(checks), 'all_checks_pass': all(c['passed'] for c in checks), 'checks': checks, 'builder_sha256': B.sha(ROOT / 'local_rig/build_combined_candidate.py'), 'fixture_script_sha256': B.sha(__file__), 'input_sha256': frozen, 'selected_inputs_unchanged': True, 'no_glb_export': True}
    B.write(OUT / 'policy-fixture-report.json', report)
    print(json.dumps({k: v for k, v in report.items() if k not in ('checks', 'input_sha256')}, indent=2))


if __name__ == '__main__':
    main()

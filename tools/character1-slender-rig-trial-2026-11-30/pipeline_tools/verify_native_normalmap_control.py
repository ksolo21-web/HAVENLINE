#!/usr/bin/env python3
"""Verify a paired, diagnostic-only Blender normal-map control without changing it."""
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
TRIAL = ROOT / 'evidence/rig_v07/cap_uv_repair/v02'
REVIEW = ROOT / 'critic_evidence/rig_v07/cap_uv_component_v02_independent'
DIAG = REVIEW / 'no_normal_map'
EXPECTED = 'f7816e3e6a611b7ba46518b8d93d74939781ae3147d58767f97dedd3952023a5'


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def read(path):
    return json.loads(Path(path).read_text())


def main():
    source = TRIAL / 'cap-uv-trial.glb'
    assert sha(source) == EXPECTED
    production = read(TRIAL / 'native_pbr/views/manifest.json')
    diagnostic = read(DIAG / 'views/manifest.json')
    requests = read(TRIAL / 'native_pbr/requests.json')
    diagnostic_requests = read(DIAG / 'requests.json')
    assert production['candidate_sha256'] == diagnostic['candidate_sha256'] == EXPECTED
    assert diagnostic['source_unchanged'] and not diagnostic['production_materials_modified_on_disk']
    assert diagnostic['status'] == 'DIAGNOSTIC_NORMALMAP_DISABLED_IN_MEMORY_NOT_DELIVERABLE'
    assert len(diagnostic['diagnostic_material_changes']) == 1
    change = diagnostic['diagnostic_material_changes'][0]
    assert change['input'] == 'Normal' and change['from_type'] == 'NORMAL_MAP'
    assert change['strength'] == 1.0
    assert diagnostic['same_frozen_scene_setup_script_sha256'] == production['renderer_script_sha256']
    for key in ['render_samples', 'fps', 'bones', 'mesh_vertices', 'mesh_polygons', 'actions', 'floor_gltf_y', 'threads']:
        assert diagnostic[key] == production[key], key
    assert len(diagnostic['views']) == diagnostic['completed_diagnostic_views'] == 2
    inputs = {str(p.relative_to(ROOT)): sha(p) for p in [source, Path(__file__),
        TRIAL / 'native_pbr/requests.json', TRIAL / 'native_pbr/views/manifest.json',
        DIAG / 'requests.json', DIAG / 'views/manifest.json',
        REVIEW / 'coincident-normal-angles.json']}
    observations = []
    for capture in diagnostic['views']:
        name = Path(capture['file']).stem
        same_request = next(r for r in requests['views'] if r['name'] == name)
        assert next(r for r in diagnostic_requests['views'] if r['name'] == name) == same_request
        original = next(v for v in production['views'] if v['file'] == capture['file'])
        for key in ['clip', 'seconds', 'angle', 'elevation', 'pose_reset', 'floor_visible', 'posed_bounds_gltf']:
            assert original[key] == capture[key], key
        image_paths = [TRIAL / 'native_pbr/views' / capture['file'], DIAG / 'views' / capture['file']]
        position_paths = [p.with_name(name + '-native-positions.npz') for p in image_paths]
        assert sha(image_paths[0]) == original['sha256'] and sha(image_paths[1]) == capture['sha256']
        a, b = [np.load(p, allow_pickle=False)['positions'] for p in position_paths]
        assert np.array_equal(a, b)
        im_a, im_b = [np.asarray(Image.open(p).convert('RGB')).astype(np.int16) for p in image_paths]
        assert im_a.shape == im_b.shape
        difference = np.abs(im_b - im_a)
        changed = np.any(difference != 0, axis=2)
        observations.append({'name': name, 'positions_exact': True, 'posed_vertex_count': len(a),
            'position_difference_max_m': 0.0, 'image_shape': list(im_a.shape),
            'pixels_changed': int(changed.sum()), 'mean_absolute_stored_RGB_channel_difference': float(difference.mean()),
            'p99_absolute_stored_RGB_channel_difference': float(np.percentile(difference, 99)),
            'maximum_absolute_stored_RGB_channel_difference': int(difference.max()),
            'image_metric_scope': 'Stored display RGB differences only; not physical radiance, contrast sufficiency or a quality score.'})
        inputs.update({str(p.relative_to(ROOT)): sha(p) for p in image_paths + position_paths})
    assert sha(source) == EXPECTED
    result = {'status': 'PAIRED_DIAGNOSTIC_MECHANICS_VERIFIED_NOT_DELIVERABLE_APPROVAL',
        'candidate_sha256': EXPECTED, 'inputs_sha256': inputs, 'same_pose_camera_lighting_settings': True,
        'native_deformed_positions_exact': True, 'glb_unchanged': True,
        'only_intended_scene_change': 'One Principled BSDF Normal Map connection disconnected in memory; source material and GLB not saved.',
        'observations': observations,
        'visual_observation': 'Both reviewed palms retain all three pale flat cap ribbons after normal-texture disconnection. This control does not resolve the visible blocker.',
        'causal_limit': 'Persistence without the normal texture rules out that texture as a sufficient explanation or solution. It supports testing the stored cap-normal discontinuity, but does not prove a normal-only edit will resolve the cap shape and shading.',
        'quality_approval': 'NOT_PROVIDED'}
    output = DIAG / 'paired-control-verification.json'
    if output.exists():
        raise FileExistsError(output)
    output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({'report': str(output), 'sha256': sha(output), 'observations': observations}, indent=2))


if __name__ == '__main__':
    main()

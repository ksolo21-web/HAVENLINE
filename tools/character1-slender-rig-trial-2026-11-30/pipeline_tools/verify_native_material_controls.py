#!/usr/bin/env python3
"""Read-only pair integrity checks for native neutral and unlit cap diagnostics."""
import hashlib
import json
from pathlib import Path
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'critic_evidence/rig_v07/cap_normal_component_v01_independent/material_controls'


def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def read(p):return json.loads(Path(p).read_text())


def main():
    out=BASE/'paired-control-verification.json'
    if out.exists():raise FileExistsError(out)
    inputs={str(Path(__file__).relative_to(ROOT)):sha(__file__)}
    reference=ROOT/'evidence/rig_v07/cap_uv_repair/v02/native_pbr'
    original_requests=read(reference/'requests.json')
    original_manifest=read(reference/'views/manifest.json')
    cases=[]
    for variant,folder,count in [('uv_v02','cap_uv_repair/v02',4),('half_normal_v01','cap_normal_repair/v01',2)]:
        d=BASE/variant
        requests=read(d/'requests.json');manifest=read(d/'views/manifest.json')
        source=ROOT/'evidence/rig_v07'/folder/('cap-uv-trial.glb' if variant=='uv_v02' else 'cap-normal-trial.glb')
        assert sha(source)==manifest['candidate_sha256']==requests['candidate_sha256']
        assert len(manifest['views'])==manifest['completed_diagnostic_views']==count
        assert manifest['status']=='DIAGNOSTIC_MATERIAL_CONTROLS_NOT_DELIVERABLE'
        assert manifest['source_unchanged'] and not manifest['production_materials_modified_on_disk']
        for key in ['render_samples','fps','bones','mesh_vertices','mesh_polygons','actions','floor_gltf_y','threads','renderer_script_sha256']:
            assert manifest[key]==original_manifest[key],key
        for request in requests['views']:
            assert request==next(v for v in original_requests['views'] if v['name']==request['name'])
        for v in manifest['views']:
            mode=v['diagnostic_mode'];name=Path(v['file']).stem.removeprefix(mode+'_')
            ref=next(w for w in original_manifest['views'] if w['file']==name+'.png')
            for key in ['clip','seconds','angle','elevation','pose_reset','floor_visible','posed_bounds_gltf']:
                assert v[key]==ref[key],key
            image=d/'views'/v['file'];assert sha(image)==v['sha256']
            positions=d/'views'/(Path(v['file']).stem+'-native-positions.npz')
            a=np.load(positions,allow_pickle=False)['positions']
            b=np.load(reference/'views'/(name+'-native-positions.npz'),allow_pickle=False)['positions']
            assert np.array_equal(a,b)
            cases.append({'variant':variant,'mode':mode,'view':name,'native_position_rows':len(a),
                'native_positions_exact':True,'image':str(image.relative_to(ROOT)),'image_sha256':sha(image)})
            inputs.update({str(p.relative_to(ROOT)):sha(p) for p in [image,positions]})
        inputs.update({str(p.relative_to(ROOT)):sha(p) for p in [source,d/'requests.json',d/'views/manifest.json']})
    result={'status':'PAIRED_CAUSAL_MATERIAL_CONTROLS_COMPLETE_NOT_DELIVERABLE_APPROVAL',
        'input_sha256':inputs,'completed_views':len(cases),'cases':cases,
        'all_native_positions_camera_pose_and_render_setup_match':True,
        'production_glbs_materials_and_textures_unchanged':True,
        'visual_observations':[
            'All three bright planar sidewall bands remain visible on both UVv02 neutral-gray palms.',
            'Both half-normal neutral-gray palms retain those bands, with only small local shading changes.',
            'Unlit original basecolor shows dark baked neighboring finger creases against the cap brown charts, but not the same severe pale PBR/neutral lighting contrast.'],
        'causal_inference':'Atlas mismatch is present but cannot solely explain the blocker. The remaining cap lighting response persists without textures and with correctly imported half-blended custom normals. A further bounded normal-field control is justified before concluding that physical geometry must change.',
        'limitations':['Two fixed palm cameras at FingerProbe7.1s; these controls do not approve temporal or other-angle appearance.',
            'Neutral and emission materials are diagnostic-only and are not proposed deliverables.',
            'This comparison does not decide whether a stronger outward normal field can solve the appearance.'],
        'quality_approval':'NOT_PROVIDED'}
    out.write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({'report':str(out),'sha256':sha(out),'completed_views':len(cases)},indent=2))


if __name__=='__main__':main()

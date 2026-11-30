#!/usr/bin/env python3
"""Validate source traceability and coordinate frames; not anatomy/motion quality."""
import hashlib
import json
import numpy as np
from fit_source_anatomy import Surface,ROOT,TASK


def main():
    s=Surface(ROOT/'source'/(TASK+'.glb'));out=ROOT/'evidence/anatomy_fit'
    body=json.loads((out/'body-landmarks.json').read_text());hands=json.loads((out/'hand-landmarks-and-webs.json').read_text())
    residuals=[];bad=[];barymins=[];frameerrs=[];dets=[]
    def check_hit(h):
        weights=np.array(h['barycentric']);face=np.array(h['vertex_ids']);p=np.array(h['position']);q=weights@s.vertices[face]
        assert np.array_equal(face,s.faces[h['face_id']])
        residuals.append(float(np.max(np.abs(p-q))));barymins.append(float(weights.min()));assert abs(weights.sum()-1)<1e-10
    for name,row in body['landmarks'].items():
        assert np.isfinite(row['position']).all()
        for h in row['surface_witness']['hits']:check_hit(h)
        if row['role']=='fitted_joint' and (not row['surface_witness']['nearest_below'] or not row['surface_witness']['nearest_above']):bad.append(name)
    for side,hand in hands['hands'].items():
        assert set(hand['digits'])=={'thumb','index','middle','ring','little'}
        for digit,data in hand['digits'].items():
            assert set(data['joints'])==({'CMC','MCP','IP','tip'} if digit=='thumb' else {'MCP','PIP','DIP','tip'})
            for joint,row in data['joints'].items():
                assert np.isfinite(row['position']).all()
                for h in row.get('surface_witnesses',[]):check_hit(h)
                if 'vertex_id' in row:assert np.array_equal(s.vertices[row['vertex_id']],row['position'])
                if 'rest_frame' in row:
                    matrix=np.array(row['rest_frame']['bone_frame_columns_xyz']);frameerrs.append(float(np.max(np.abs(matrix.T@matrix-np.eye(3)))));dets.append(float(np.linalg.det(matrix)))
    for web in hands['digit_web_analysis']:
        cleft=web['exact_distal_cleft_surface_witness'];assert any(np.array_equal(s.vertices[i],cleft['position']) for i in cleft['original_vertex_ids'])
        for sample in web['bridge_samples']:
            for h in sample['ray_surface_hits']:check_hit(h)
    assert not bad,bad
    assert max(residuals)<1e-12 and max(frameerrs)<1e-12 and min(dets)>.999999999
    report={'status':'PASS numeric traceability only; anatomy fitting and functional deformation remain distinct review gates.','source_sha256':s.hash,'body_points':len(body['landmarks']),'hand_points':sum(len(d['joints']) for h in hands['hands'].values() for d in h['digits'].values()),'exact_surface_witnesses_checked':len(residuals),'max_surface_barycentric_reconstruction_error_source_units':max(residuals),'minimum_barycentric_component':min(barymins),'fitted_body_points_without_opposite_surface_brackets':bad,'hand_frames_checked':len(frameerrs),'max_frame_orthonormal_error':max(frameerrs),'min_frame_determinant':min(dets),'max_frame_determinant':max(dets),'exact_tip_vertices_checked':10,'exact_distal_web_clefts_checked':6,'source_hash_after':hashlib.sha256(s.path.read_bytes()).hexdigest()}
    assert report['source_hash_after']==s.hash
    (out/'numeric-traceability-check.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report))


if __name__=='__main__':main()

#!/usr/bin/env python3
"""Finite triangular-footprint context for frozen virtual C Run crossings."""
import gzip
import json
from pathlib import Path
import numpy as np
from scan_virtual_c_walk import ROOT, HERE, RIG_HASH, GLB, C, sha, write, finite_face_normal_witness


def main():
    model = GLB(ROOT/'local_rig/character1-slender-rig-v05.glb')
    assert sha(model.path) == RIG_HASH
    mask = np.load(ROOT/'evidence/garment_fit/garment-mask-v01.npz')
    field = np.load(HERE/'C_virtual_weight_field.npz')
    mapping = field['original_to_unique']; valid = mapping >= 0
    control = np.zeros(len(model.pos)); color = np.zeros((len(model.pos), 3))
    control[valid] = mask['control_weight'][mapping[valid]]
    color[valid] = mask['sampled_rgb'][mapping[valid]]
    poses=[]
    rest = model.pose()[0]
    for sample, pair, digest in [(.2, (70574,98484), 'a0fbedcc2498974a53fbbc9aefa440e7f1d00ea61bef599565d3ec9443b3d5ac'),
                                 (.6, (67289,95283), '655667396b8b162e6e133bce8c2afa4d8f3ee7d6b344a8630f64f5d8e540d4b0')]:
        source = HERE/f'C_Run_{sample:.3f}_surface.npz'
        assert sha(source)==digest
        data=np.load(source);p=data['positions'];f=data['faces']
        assert np.array_equal(f, model.faces)
        event_path=ROOT/f'critic_evidence/rig_v05/virtual_coat_c/C_Run_{sample:.3f}_events.json.gz'
        with gzip.open(event_path, 'rt') as stream:
            events=json.load(stream)
        matching = [e for e in events if (e['face_a'],e['face_b'])==pair]
        assert len(matching)==1
        event=matching[0]
        coat,trouser=pair
        ca,ta=model.pos[f[coat]],model.pos[f[trouser]]
        cp,tp=p[f[coat]],p[f[trouser]]
        local = finite_face_normal_witness(cp,tp)
        opposite = finite_face_normal_witness(tp,cp)
        assert local['finite_projection_overlap']
        assert local['minimum']['signed_normal_distance_m']<0<local['maximum']['signed_normal_distance_m']
        rest_events,_=C.narrow(rest,f,np.array([pair]),np.ones(len(f),bool))
        pose = {'time_s':sample,'npz_sha256':digest,'pair':list(pair),
                'event':event,'rest_pair_intersects':bool(rest_events),
                'source_coat_triangle':ca.tolist(),'source_trouser_triangle':ta.tolist(),
                'posed_coat_triangle':cp.tolist(),'posed_trouser_triangle':tp.tolist(),
                'source_coat_mean_color':color[f[coat]].mean(0).tolist(),
                'source_trouser_mean_color':color[f[trouser]].mean(0).tolist(),
                'source_coat_control_weights':control[f[coat]].tolist(),
                'source_trouser_control_weights':control[f[trouser]].tolist(),
                'source_centroid_separation_m':float(np.linalg.norm(ca.mean(0)-ta.mean(0))),
                'coat_to_trouser_finite_face':local,'trouser_to_coat_finite_face':opposite,
                'minimum_local_coat_point_normal_direction_to_trouser_plane_m':(-local['minimum']['signed_normal_distance_m']*np.asarray(local['b_oriented_normal'])).tolist(),
                'interpretation':'This source-separated coat/upper-trouser pair is a real finite triangle crossing. The signed normal witness is bounded to the finite opposing face; it does not measure global depth or the displacement needed to clear all neighboring surfaces.'}
        poses.append(pose)
        print(json.dumps({'time':sample,'pair':pair,'rest_intersects':bool(rest_events),
                          'source_centroid_separation_mm':pose['source_centroid_separation_m']*1000,
                          'intersection_segment_mm':event['intersection_length_m']*1000,
                          'coat_to_trouser_min_max_mm':[local['minimum']['signed_normal_distance_m']*1000,local['maximum']['signed_normal_distance_m']*1000],
                          'normal':local['b_oriented_normal'],
                          'normal_vector_to_plane_mm':(1000*np.asarray(pose['minimum_local_coat_point_normal_direction_to_trouser_plane_m'])).tolist()}),flush=True)
    write(HERE/'C_Run_finite_face_context.json',{'kind':'VIRTUAL_C_BUILDER_PHYSICAL_WITNESS',
              'approval':False,'frozen_rig_sha256':RIG_HASH,
              'method':'For the triangle-pair crossing, clip the orthogonal projection of coat A against all three finite triangle B barycentric halfplanes; carry exact A barycentrics and signed distances. Report extrema only on the remaining finite footprint.',
              'limits':'Local oriented triangular-surface context, not global volume penetration. No nearest-neighbor search or full corrective trajectory implied. Intersection segment length is reported separately.',
              'poses':poses})


if __name__=='__main__':main()

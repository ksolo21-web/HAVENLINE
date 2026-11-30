#!/usr/bin/env python3
"""Actual textured same-camera thumb CMC controls; no PBR/quality approval."""
import os
from pathlib import Path
import json
import numpy as np
from fit_thumb_motion import ROOT, Trial, sha
from diagnose_thumb_cmc_spherical import SphericalCmc
import render_glb as renderer


def main():
    os.environ['RIG_CRITIC_RASTER_LIBRARY'] = str(ROOT/'pipeline_tools/source_identity_raster.so')
    candidate = ROOT/'local_rig/character1-slender-rig-v05.glb'
    semantics = ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    proposal = ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    trial = Trial(candidate, proposal, semantics)
    frozen = renderer.GLB(candidate)
    sphere = SphericalCmc(trial)
    out = ROOT/'evidence/rig_v05/thumb_cmc_spherical_diagnosis/views'
    out.mkdir(parents=True, exist_ok=True)
    if (out/'manifest.json').exists():
        raise FileExistsError(out/'manifest.json')
    cameras = [('palmar', 0., -70.), ('web_oblique', 35., -30.), ('outer_edge', 90., 0.)]
    center, span = np.array([.756, .430, -.015]), .205
    files = []
    for t in [5.75, 6.85]:
        local, world = trial.mixer.matrices(*trial.mixer.sample_local('HandRanges', t))
        variants = [('frozen_v05', frozen.pose(trial.mixer.animations['HandRanges'], t)),
                    ('branch_partition', trial.mixer.skin(world)),
                    ('pure_spherical', sphere.evaluate('HandRanges', t)[:2])]
        for variant, (positions, normals) in variants:
            archive = out/f'{variant}-{t:.3f}-positions_normals.npz'
            np.savez_compressed(archive, positions=positions, normals=normals)
            trial.model.pose = lambda *args, p=positions, n=normals: (p, n)
            for title, angle, elevation in cameras:
                path = out/f'{variant}-{t:.3f}-{title}.png'
                renderer.render(trial.model, path, angle=angle, elevation=elevation, size=(1000,1000),
                                center=center, span=span, caption=f'{variant} | HandRanges {t:.3f} | {title}')
                files.append({'variant':variant,'time':t,'view':title,'angle':angle,'elevation':elevation,
                              'centerM':center.tolist(),'verticalSpanM':span,'path':str(path.relative_to(ROOT)),
                              'sha256':sha(path),'poseArchive':str(archive.relative_to(ROOT)),'poseSha256':sha(archive)})
                print(json.dumps({'rendered':str(path.relative_to(ROOT))}),flush=True)
        order = [out/f'{v}-{t:.3f}-{view}.png' for view,_,_ in cameras for v,_ in variants]
        renderer.sheet(order,out/f'HandRanges-{t:.3f}-comparison.jpg',columns=3,thumb=(600,600))
    rest, normals = frozen.pose()
    trial.model.pose = lambda *args: (rest,normals)
    for title, angle, elevation in cameras:
        path = out/f'rest-{title}.png'
        renderer.render(trial.model,path,angle=angle,elevation=elevation,size=(1000,1000),
                        center=center,span=span,caption=f'Frozen rest | {title}')
    manifest={'status':'ACTUAL_TEXTURED_DIAGNOSTIC_RENDER_NO_PBR_OR_QUALITY_APPROVAL',
              'candidateSha256':sha(candidate),'branchWeightsSha256':sha(proposal),'codeSha256':sha(__file__),
              'rendererSha256':sha(Path(renderer.__file__)),'rasterSha256':sha(ROOT/'pipeline_tools/source_identity_raster.so'),
              'views':files,'wholeMeshDrawnWithNoFaceExclusions':True,'posedVerticesExactToNamedEvaluator':True}
    (out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')


if __name__=='__main__':
    main()

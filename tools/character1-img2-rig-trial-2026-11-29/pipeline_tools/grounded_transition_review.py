#!/usr/bin/env python3
"""Grounded offline transition REVIEW, preserving GLBs and original mixer.

The original mix_pose function is extracted unchanged from the critic's
diagnostic using the Python AST. Only a common vertical translation follows
its TRS blend. This does not export clips or integrate any game runtime.
"""
import argparse
import ast
import hashlib
import json
from pathlib import Path
import subprocess
import sys

import numpy as np
from scipy.spatial.transform import Rotation

HERE=Path(__file__).resolve().parent
ROOT=HERE.parent
sys.path.insert(0,str(ROOT/'critic_evidence'))
from full_cycle import GLB,render,sheet
sys.path.insert(0,str(HERE))
from review_grounding import ground_review_pose,verify_formula,TARGET_FLOOR_M,SMOOTH_HALF_WIDTH_M

SOURCE_HASH='639be377fe8d492370ff1e636ede6003f72b412addcdd769776f20c485b3b5e4'
CANDIDATE_HASH='0a164a31f353e4b249e9084e27100fb76e200b3a81396c9dd4c01f4c864d6f75'
T=.20
ORIGINAL=ROOT/'critic_evidence/offline_transitions.py'


def digest(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def write_json(path,value):Path(path).write_text(json.dumps(value,indent=2,allow_nan=False)+'\n')


def reference_mixer():
    tree=ast.parse(ORIGINAL.read_text(),filename=str(ORIGINAL))
    function=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='mix_pose')
    code=compile(ast.Module(body=[function],type_ignores=[]),str(ORIGINAL),'exec')
    namespace={'np':np,'Rotation':Rotation,'T':T}
    exec(code,namespace)
    return namespace['mix_pose'],hashlib.sha256(ast.dump(function,include_attributes=False).encode()).hexdigest()


def prepare(args):
    assert digest(args.candidate)==CANDIDATE_HASH
    assert digest(args.source)==SOURCE_HASH
    original_hash=digest(ORIGINAL)
    models={'candidate':GLB(args.candidate),'source':GLB(args.source)}
    mix_pose,mixer_ast_hash=reference_mixer()
    manifest={'candidate':{'path':str(args.candidate.resolve()),'sha256':CANDIDATE_HASH},'source':{'path':str(args.source.resolve()),'sha256':SOURCE_HASH},'original_diagnostic':{'path':str(ORIGINAL),'sha256':original_hash,'mix_pose_AST_sha256':mixer_ast_hash,'unmodified':True},'status':'PREPARING','scope':'OFFLINE REVIEW MIXER ONLY. No baked transition clips, no Godot/runtime integration claim, no modification of either GLB or original diagnostic.','mixer':'Unchanged original local-TRS mixer,0.20s smoothstep weight/common smoothly blended cadence; whole-character vertical correction after mixing.','grounding':{'target_floor_m':TARGET_FLOOR_M,'half_width_m':SMOOTH_HALF_WIDTH_M,'formula':'x=0.0001-raw_min_y; a=0.00025; lift=0 if x<=-a, (x+a)^2/(4*a) if -a<x<a, x if x>=a','same_formula_source_and_candidate':True,'normals':'Unchanged','synthetic_checks':verify_formula()},'limitations':['The lift is C1 as a function of raw minimum height. A minimum over vertices need not itself be C1 in time.','100 sampled poses establish tested-pose behavior, not continuous-time floor or collision guarantees.','Vertical translation preserves relative self-clearance; locomotion speed/contact physics is not integrated.'],'transitions':[]}
    lower=models['candidate'].pose()[0][:,1]<.55
    original_manifest_path=args.original_review/'manifest.json'
    if original_manifest_path.exists():
        old=json.loads(original_manifest_path.read_text())
        assert old['candidate']['sha256']==CANDIDATE_HASH and old['source']['sha256']==SOURCE_HASH
    for fr,to in [('Walk','Run'),('Run','Walk')]:
        for initial in [0.,.5]:
            name=f'{fr}_to_{to}_phase{initial:.1f}'
            folder=args.out/name;folder.mkdir(parents=True,exist_ok=True)
            arrays={k:[] for k in ['candidate_raw_positions','candidate_corrected_positions','candidate_normals','source_raw_positions','source_corrected_positions','source_normals']}
            metrics=[];times=np.linspace(0,T,25)
            old_path=args.original_review/name/'candidate_surface_120hz.npz'
            original_positions=np.load(old_path)['positions'] if old_path.exists() else None
            for ti,t in enumerate(times):
                result={};ev={'t':float(t)}
                for version,m in models.items():
                    af=next(i for i,a in enumerate(m.j['animations']) if a['name']==fr)
                    at=next(i for i,a in enumerate(m.j['animations']) if a['name']==to)
                    raw,n,meta=mix_pose(m,af,at,float(t),initial)
                    corrected,corrected_normals,ground=ground_review_pose(raw,n)
                    assert np.isfinite(corrected).all() and np.isfinite(n).all()
                    assert corrected_normals is n
                    assert np.array_equal(corrected[:,[0,2]],raw[:,[0,2]])
                    assert ground['corrected_floor_m']>=TARGET_FLOOR_M-1e-14
                    uniform_error=float(np.abs((corrected[:,1]-raw[:,1])-ground['lift_m']).max())
                    assert uniform_error<1e-14
                    if ti in (0,24):assert ground['lift_m']==0.,(name,ti,ground)
                    arrays[version+'_raw_positions'].append(raw)
                    arrays[version+'_corrected_positions'].append(corrected)
                    arrays[version+'_normals'].append(n)
                    ev[version]={**ground,'normals_exactly_unchanged':True,'xz_exactly_unchanged':True,'max_uniform_y_shift_error_m':uniform_error,'endpoint_lift_zero':ground['lift_m']==0. if ti in (0,24) else None}
                    result[version]=(raw,corrected)
                cr,cc=result['candidate'];sr,sc=result['source']
                assert ev['candidate']['raw_floor_m']==ev['source']['raw_floor_m']
                assert ev['candidate']['lift_m']==ev['source']['lift_m']
                ev.update(meta)
                ev['source_candidate_lift_exactly_equal']=True
                ev['raw_lower_surface_max_delta_m']=float(np.linalg.norm(cr[lower]-sr[lower],axis=1).max())
                ev['corrected_lower_surface_max_delta_m']=float(np.linalg.norm(cc[lower]-sc[lower],axis=1).max())
                assert ev['raw_lower_surface_max_delta_m']==ev['corrected_lower_surface_max_delta_m']==0.
                if original_positions is not None:
                    assert np.array_equal(cr.astype('f4'),original_positions[ti]),('raw_mixer_drift',name,ti)
                    ev['raw_float32_positions_match_original_diagnostic']=True
                metrics.append(ev)
            archive=folder/'poses_float64_120hz.npz'
            np.savez_compressed(archive,times=times,**{k:np.asarray(v,dtype=np.float64) for k,v in arrays.items()})
            transition={'name':name,'from':fr,'to':to,'initial_phase':initial,'duration':T,'samples':25,'sample_hz':120,'metrics':metrics,'surface_archive':str(archive),'rendered_frames':0,'frame_sheets':[],'videos':[]}
            manifest['transitions'].append(transition)
            write_json(args.out/'manifest.json',manifest)
            print(json.dumps({'stage':'poses_ready','transition':name,'poses':25,'raw_floor_min_m':min(e['candidate']['raw_floor_m'] for e in metrics),'max_lift_m':max(e['candidate']['lift_m'] for e in metrics),'corrected_floor_min_m':min(e['candidate']['corrected_floor_m'] for e in metrics),'endpoints_zero':all(metrics[i]['candidate']['lift_m']==0 for i in [0,24])}),flush=True)
    assert digest(ORIGINAL)==original_hash and digest(args.candidate)==CANDIDATE_HASH and digest(args.source)==SOURCE_HASH
    manifest['status']='POSES_READY_FOR_INDEPENDENT_RETEST'
    manifest['hashes_unchanged_after_pose_generation']=True
    write_json(args.out/'manifest.json',manifest)
    return manifest


def render_review(args,manifest):
    models={'candidate':GLB(args.candidate),'source':GLB(args.source)}
    views=[('front',0,np.array([0,.86,0]),2.02),('side',90,np.array([0,.86,0]),2.02),('legs_front',0,np.array([0,.5,0]),1.29),('legs_side',90,np.array([0,.5,0]),1.29)]
    for tr in manifest['transitions']:
        folder=args.out/tr['name'];data=np.load(tr['surface_archive']);files={v:[] for v,_,_,_ in views}
        short=f"{tr['from'][0]}→{tr['to'][0]} φ{tr['initial_phase']:.1f}"
        for ti,t in enumerate(data['times']):
            p,n=data['candidate_corrected_positions'][ti],data['candidate_normals'][ti]
            for title,az,center,span in views:
                destination=folder/title;destination.mkdir(exist_ok=True)
                file=destination/f'{ti:04d}.png'
                render(models['candidate'],p,n,az,center,span,size=(540,640),label=f'GROUND REVIEW {short} {t:.4f}s {title}').save(file)
                files[title].append(file)
            if ti in [0,12,24]:
                p,n=data['source_corrected_positions'][ti],data['source_normals'][ti]
                render(models['source'],p,n,90,np.array([0,.5,0]),1.29,size=(640,640),label=f'SOURCE GROUND REVIEW {short} {t:.4f}s').save(folder/f'source_side_{ti}.png')
        for title,paths in files.items():
            jpg=folder/f'{title}_frames.jpg';sheet(paths,jpg,columns=7,thumb=(270,320))
            video=folder/f'{title}.mp4'
            subprocess.run(['ffmpeg','-y','-loglevel','error','-framerate','120','-i',str(folder/title/'%04d.png'),'-c:v','libx264','-crf','20','-pix_fmt','yuv420p',str(video)],check=True)
            tr['frame_sheets'].append(str(jpg));tr['videos'].append(str(video))
        tr['rendered_frames']=100;tr['video_frame_rate']=120
        write_json(args.out/'manifest.json',manifest)
        print(json.dumps({'stage':'rendered','transition':tr['name'],'four_view_frames':100,'videos':4,'sheets':4}),flush=True)
    assert digest(args.candidate)==CANDIDATE_HASH and digest(args.source)==SOURCE_HASH
    assert digest(ORIGINAL)==manifest['original_diagnostic']['sha256']
    manifest['status']='RENDERED_PENDING_INDEPENDENT_REVIEW'
    manifest['hashes_unchanged_after_rendering']=True
    write_json(args.out/'manifest.json',manifest)
    print(json.dumps({'status':manifest['status'],'manifest':str(args.out/'manifest.json'),'poses':100,'candidate_view_frames':400}),flush=True)


def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--candidate',type=Path,default=ROOT/'meshy_output/havenline-character-copy/adapted_candidate_v4/Havenline-Character1-Img2-Adapted-Copy-v4.glb')
    ap.add_argument('--source',type=Path,default=ROOT/'source_assets/repo_Character1Fresh.glb')
    ap.add_argument('--out',type=Path,default=Path('/dev/shm/5965ad90f4e4-v4-grounded-transitions'))
    ap.add_argument('--original-review',type=Path,default=Path('/dev/shm/5965ad90f4e4-v4-transitions'))
    ap.add_argument('--prepare-only',action='store_true')
    ap.add_argument('--render-only',action='store_true')
    args=ap.parse_args();args.out.mkdir(parents=True,exist_ok=True)
    manifest=json.loads((args.out/'manifest.json').read_text()) if args.render_only else prepare(args)
    if not args.prepare_only:render_review(args,manifest)


if __name__=='__main__':main()

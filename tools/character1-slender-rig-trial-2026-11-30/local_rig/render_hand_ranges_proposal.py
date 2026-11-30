#!/usr/bin/env python3
"""Render every frame of the proposed HandRanges keys from six hand views.

Actual stored key interpolation and actual skinned geometry are used. Named
helper transforms are evaluated analytically here; the final GLB's baked
helper interpolation still requires its own independent review.
"""
from pathlib import Path
import argparse
import hashlib
import json
import math
import os
import subprocess
import numpy as np
from fit_thumb_motion import ROOT,Trial,sha
from test_functional_thumb_paths import NamedHandSkin
import render_glb as renderer


def make_trial(keys,weights,contract):
    trial=Trial(ROOT/'local_rig/character1-slender-rig-v05.glb',ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz',ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json')
    skin=NamedHandSkin(trial,weights,contract)
    with np.load(keys)as z:times=z['HandRanges_times'].copy();rot=z['HandRanges_rotations'].copy();trans=z['HandRanges_translations'].copy();names=z['joint_names'].tolist()
    tracks=[]
    for i,name in enumerate(names):
        node=trial.names[name];tracks.extend([(node,'rotation',times,rot[:,i],'LINEAR'),(node,'translation',times,trans[:,i],'LINEAR')])
    trial.mixer.tracks['ProposedHandRanges']=tracks
    return trial,skin,times


def camera_basis(view):
    az,el=math.radians(view['angle']),math.radians(view['elevation'])
    direction=np.array([math.sin(az)*math.cos(el),math.sin(el),math.cos(az)*math.cos(el)])
    right=np.cross([0,1,0],direction);right/=np.linalg.norm(right)
    return np.column_stack((right,np.cross(direction,right),direction))


def frame_bounds(p,view,size):
    """Use the renderer's exact orthographic projection, including caption."""
    W,H=size;v=(p[view['hand_rows']]-view['center'])@view['basis']
    scale=(H-65)/view['span'];xy=np.c_[v[:,0]*scale+W/2,-v[:,1]*scale+H/2]
    lo,hi=xy.min(0),xy.max(0)
    ok=bool(lo[0]>=0 and hi[0]<W and lo[1]>=48 and hi[1]<H)
    return {'minPixels':lo.tolist(),'maxPixels':hi.tolist(),'insideImageBelowCaption':ok}


def set_camera_envelopes(trial,skin,times,views):
    """Fit static cameras to every hand row at all actual capture times."""
    for v in views:v['bounds_min']=np.full(3,np.inf);v['bounds_max']=np.full(3,-np.inf)
    for i,t in enumerate(times):
        _,world=trial.mixer.matrices(*trial.mixer.sample_local('ProposedHandRanges',float(t)));p,_=skin.evaluate(world)
        for v in views:
            xyz=p[v['hand_rows']]@v['basis'];v['bounds_min']=np.minimum(v['bounds_min'],xyz.min(0));v['bounds_max']=np.maximum(v['bounds_max'],xyz.max(0))
        if i%48==0:print(json.dumps({'envelopePosesCompleted':i+1,'totalEnvelopePoses':len(times)}),flush=True)
    for v in views:
        center=(v['bounds_min']+v['bounds_max'])/2
        v['center']=(v['basis']@center).tolist()
        v['span']=max(.255,float(np.max(v['bounds_max'][:2]-v['bounds_min'][:2]))*1.20)


def main():
    base=ROOT/'evidence/rig_v05/functional_thumb_opposition';parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--weights',type=Path,default=base/'finger_pip_volume/v02/half_angle/hand_weights_overlay.npz')
    parser.add_argument('--contract',type=Path,default=base/'finger_pip_volume/v02/half_angle/helper_contract.json')
    parser.add_argument('--keys',type=Path,default=base/'hand_ranges_keys_v01/motion-keys.npz')
    parser.add_argument('--out',type=Path,default=base/'hand_ranges_keys_v01/full_cycle_views_envelope_pip_v02')
    parser.add_argument('--framing',choices=['fixed-envelope','legacy-closeup'],default='fixed-envelope')
    parser.add_argument('--fps',type=int,default=24);args=parser.parse_args()
    args.out=args.out.resolve();args.weights=args.weights.resolve();args.contract=args.contract.resolve();args.keys=args.keys.resolve()
    args.out.mkdir(parents=True,exist_ok=True)
    if(args.out/'manifest.json').exists():raise FileExistsError(args.out/'manifest.json')
    os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
    trial,skin,keytimes=make_trial(args.keys,args.weights,args.contract);model=trial.model
    duration=float(keytimes[-1]);times=np.unique(np.r_[np.arange(0,duration,1/args.fps),duration])
    views=[]
    with np.load(args.weights)as z:hand_mask=z['accessor_row_mask'].astype(bool)
    referenced=np.zeros(len(model.pos),bool);referenced[np.unique(model.faces)]=True
    for side,sign in [('L',1),('R',-1)]:
        for label,angle,elevation in [('palmar',0,-65),('oblique',sign*35,-20),('edge',0,0)]:
            folder=args.out/f'{side}_{label}';folder.mkdir(exist_ok=True)
            view={'side':side,'view':label,'angle':angle,'elevation':elevation,'center':[sign*.744,.412,-.025],'span':.255,'folder':folder,
                  'hand_rows':np.flatnonzero(hand_mask & referenced & (model.pos[:,0]*sign>0))}
            view['basis']=camera_basis(view);views.append(view)
    exact_phases=[.9,2.7,4.4,5.75,6.85,8.4]
    envelope_times=np.unique(np.r_[times,exact_phases])
    if args.framing=='fixed-envelope':set_camera_envelopes(trial,skin,envelope_times,views)
    frames=[]
    for i,t in enumerate(times):
        local,world=trial.mixer.matrices(*trial.mixer.sample_local('ProposedHandRanges',float(t)));p,n=skin.evaluate(world)
        model.pose=lambda *args,p=p,n=n:(p,n)
        frame={'frame':i,'clipTimeS':float(t),'allPositionRowsSha256':hashlib.sha256(p.tobytes()).hexdigest(),'captures':[]}
        for view in views:
            path=view['folder']/f'{i:04d}.png';renderer.render(model,path,angle=view['angle'],elevation=view['elevation'],
                center=np.array(view['center']),span=view['span'],size=(760,760),caption=f'HandRanges proposal | {view["side"]} {view["view"]} | {t:.3f}s')
            coverage=frame_bounds(p,view,(760,760))
            if args.framing=='fixed-envelope':assert coverage['insideImageBelowCaption']
            frame['captures'].append({'view':view['side']+'_'+view['view'],'path':str(path.relative_to(ROOT)),'sha256':sha(path),'handCoverage':coverage})
        frames.append(frame)
        if i%24==0:print(json.dumps({'framesCompleted':i+1,'totalFrames':len(times),'viewsPerFrame':len(views)}),flush=True)
    outputs=[]
    for view in views:
        folder=view['folder'];video=folder/'full-cycle.mp4'
        subprocess.run(['ffmpeg','-loglevel','error','-y','-framerate',str(args.fps),'-i',str(folder/'%04d.png'),'-c:v','libx264','-preset','fast','-crf','19','-pix_fmt','yuv420p','-movflags','+faststart',str(video)],check=True)
        sheets=[]
        for start in range(0,len(times),24):
            path=folder/f'chronological-{start:04d}-{min(start+23,len(times)-1):04d}.jpg'
            renderer.sheet([folder/f'{i:04d}.png'for i in range(start,min(start+24,len(times)))],path,columns=6,thumb=(260,260));sheets.append({'path':str(path.relative_to(ROOT)),'sha256':sha(path)})
        phases=[];phase_coverage=[]
        for t in exact_phases:
            local,world=trial.mixer.matrices(*trial.mixer.sample_local('ProposedHandRanges',t));p,n=skin.evaluate(world);model.pose=lambda *args,p=p,n=n:(p,n)
            path=folder/f'phase-{t:.2f}.png';renderer.render(model,path,angle=view['angle'],elevation=view['elevation'],center=np.array(view['center']),span=view['span'],size=(1000,1000),caption=f'HandRanges proposal | {view["side"]} {view["view"]} | exact {t:.2f}s')
            phases.append(path)
            coverage=frame_bounds(p,view,(1000,1000))
            if args.framing=='fixed-envelope':assert coverage['insideImageBelowCaption']
            phase_coverage.append({'clipTimeS':t,**coverage})
        phase_sheet=folder/'six-exact-phases.jpg';renderer.sheet(phases,phase_sheet,columns=3,thumb=(600,600))
        outputs.append({'side':view['side'],'view':view['view'],'angle':view['angle'],'elevation':view['elevation'],'centerM':view['center'],'spanM':view['span'],
            'handRows':len(view['hand_rows']),'handRowIdsSha256':hashlib.sha256(view['hand_rows'].astype('<i8').tobytes()).hexdigest(),
            'video':str(video.relative_to(ROOT)),'videoSha256':sha(video),'chronologicalSheets':sheets,'exactPhaseSheet':str(phase_sheet.relative_to(ROOT)),'exactPhaseSheetSha256':sha(phase_sheet),'exactPhaseCoverage':phase_coverage})
    inputs=[args.keys,args.weights,args.contract,ROOT/'local_rig/character1-slender-rig-v05.glb']
    manifest={'status':'FULL_CYCLE_ACTUAL_KEY_RENDER_PROPOSAL_NOT_APPROVED','inputSha256':{str(p.relative_to(ROOT)):sha(p)for p in inputs},
        'codeSha256':sha(__file__),'rendererSha256':sha(Path(renderer.__file__)),'frameRate':args.fps,'frameCount':len(times),'durationS':duration,'frames':frames,'views':outputs,
        'framing':{'mode':args.framing,'envelopePoseCount':len(envelope_times),'method':'Fixed camera projection envelope of all referenced hand-mask rows on each source side at every captured time, including six exact phases. Twenty percent span padding; explicit pixel bounds exclude the caption. No tracking or pose editing.','allCapturedHandRowsInsideImage':all(c['handCoverage']['insideImageBelowCaption']for f in frames for c in f['captures'])and all(c['insideImageBelowCaption']for v in outputs for c in v['exactPhaseCoverage'])},
        'scope':'Both hands, three meaningful views, entire proposed9.4second HandRanges at stated playback rate with exact stored float32 key interpolation. CMC/DIP/PIP helpers evaluated from their named analytic world rules. This is a pre-export deformation review; final GLB sampled helper interpolation and later MCP skin proposal are separate checks.'}
    (args.out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n');print(args.out/'manifest.json',flush=True)


if __name__=='__main__':main()

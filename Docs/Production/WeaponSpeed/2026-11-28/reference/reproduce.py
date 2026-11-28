#!/usr/bin/env python3
"""Recompute recording-time fits; optionally bind and extract original B frames.
Requires Python 3, numpy, scipy; optional original-video verification also needs
ffprobe, ffmpeg and Pillow. This does not run or approve the Havenline runtime.
"""
import argparse, hashlib, json, math, subprocess
from pathlib import Path
import numpy as np
from scipy.optimize import minimize_scalar

def fit_ellipse(points, drift=False):
    p=[q for q in points if q['accepted']]
    t=np.array([q['pts_s'] for q in p]);t=t-t[0]
    xy=np.array([q['centroid_xy'] for q in p])
    def evaluate(period, details=False):
        w=2*np.pi*t/period
        d=np.column_stack(([np.ones_like(t),t] if drift else [np.ones_like(t)])+[np.cos(w),np.sin(w)])
        coefficients=np.linalg.lstsq(d,xy,rcond=None)[0]
        residual=xy-d@coefficients;loss=float(np.mean(np.sum(residual**2,axis=1)))
        return (loss,coefficients,residual) if details else loss
    grid=np.linspace(.65,1.15,1001);k=int(np.argmin([evaluate(x) for x in grid]));lo=grid[max(k-1,0)];hi=grid[min(k+1,len(grid)-1)]
    z=minimize_scalar(evaluate,bounds=(lo,hi),method='bounded',options={'xatol':1e-12});period=float(z.x);loss,coef,res=evaluate(period,True)
    return {'method':'Least-squares sinusoidal projected orbit with '+('linear center drift' if drift else 'constant center'),'period_s_per_revolution':period,'revolutions_per_recording_second':1/period,'degrees_per_recording_second':360/period,'radial_residual_rms_px':math.sqrt(loss),'accepted_points':len(p),'pts_range_s':[p[0]['pts_s'],p[-1]['pts_s']],'time_origin_s':p[0]['pts_s'],'coefficients_xy':coef.tolist(),'residual_xy_px':res.tolist()}

def fit_pattern(points,v):
    t=np.array([q['pts_s'] for q in points]);u=t-t[0];xy=np.array([q['centroid_xy'] for q in points]);theta=np.arctan2((xy[:,1]-v['cy'])/v['ry'],(xy[:,0]-v['cx'])/v['rx'])
    phase3=np.unwrap(3*theta);coef=np.polyfit(u,phase3,1);res=(phase3-np.polyval(coef,u))/3*180/np.pi
    period=float(6*np.pi/abs(coef[0]));inc=np.diff(phase3)/3*180/np.pi
    return {**v,'period_s_per_revolution':period,'revolutions_per_recording_second':1/period,'per_head_angular_residual_rms_degrees':float(np.sqrt(np.mean(res**2))),'phase3_radians':phase3.tolist(),'per_head_phase_increment_degrees':inc.tolist(),'slope_phase3_radians_per_second':float(coef[0]),'intercept_phase3_radians':float(coef[1]),'observed_phase_span_revolutions':float(abs(phase3[-1]-phase3[0])/(6*np.pi)),'monotone_observed_direction':bool(np.all(inc<0)),'included_in_descriptive_period_range':not v.get('exclude_from_period_summary',False)}

def compute(inp):
    starter=fit_ellipse(inp['starter']);starter_d=fit_ellipse(inp['starter'],True)
    short=fit_ellipse(inp['short_post_same_head_hypothesis']);short_d=fit_ellipse(inp['short_post_same_head_hypothesis'],True)
    variants=[fit_pattern(inp['long_post_threefold_pattern'],v) for v in inp['long_pattern_variants']]
    valid=[v['period_s_per_revolution'] for v in variants if v['included_in_descriptive_period_range']];baseline=variants[0]
    return {'schema':'havenline-recording-orbit-measurements-v1','date':'2026-11-28','scope':'Frame-by-frame original-video timestamp analysis only. No continuous playback/audio approval, no runtime execution, no native speed tier certification.','timing_authority':'Decoded original source B best_effort_timestamp_time, not nominal frame rate or derived 10 Hz clip timing.','source_B':inp['source_B'],'starter_constant_center':starter,'starter_linear_center_drift':starter_d,'short_post_single_head_continuity_hypothesis_constant_center':short,'short_post_single_head_continuity_hypothesis_linear_center_drift':short_d,'long_post_threefold_pattern':{'pts_range_s':[inp['long_post_threefold_pattern'][0]['pts_s'],inp['long_post_threefold_pattern'][-1]['pts_s']],'accepted_points':len(inp['long_post_threefold_pattern']),'method':'Angle of any visible one of three similar heads, corrected by stated projected ellipse; multiply angle by 3, unwrap, linear-fit against PTS, then divide fitted rate by 3. Physical head identity is not asserted.','variants':variants,'descriptive_valid_model_period_range_s':[min(valid),max(valid)],'baseline_recording_rate_ratio_to_starter':starter['period_s_per_revolution']/baseline['period_s_per_revolution'],'uncertainty':'Model sensitivity, not a statistical confidence interval. Ellipse/center, projected head-centroid shape changes, player/camera movement, occlusion, repeated video poses and source editing remain unbounded systematic risks. The stress case exhibits an unwrap alias and is excluded, not treated as another physical speed tier.'},'count_observation':{'before':1,'after_first_observed_axe_purchase':3,'proof':'one-versus-three-heads.jpg and post-upgrade-consecutive-cycle.jpg','purchase_window_context_s':[13.0,14.2],'purchase_window_provenance':'Existing bound source-ledger.json / Locked-sequences README; this analyst did not freshly time the purchase trigger itself.'},'historical_measurement_context':{'period_s':0.8863371772158762,'radial_residual_rms_sheet_px':6.792316930582085,'timing_basis':'Existing B5.40–6.50 sampled reference sheet; distinct from fresh decoded PTS fit.','source':'source-bindings.json binds exact historical measurement object.'},'current_native_source_observation':{'commit':'fad3af0a45e94262737077ae513827b5042adb41','path':'HavenlineLevel1/weapon_orbit.gd','period_s':0.89,'upgraded_radius_ratio':1.23,'qualification':'Read-only source constants; no runtime test or new target approval.'},'conclusion':'The first upgrade clearly adds heads (1 to 3). Fresh recording-time fits are roughly 0.885 s/rev before and 0.86 s/rev after. A modest apparent increase is compatible with the measured segment, but neither its exact amount nor an upgrade-caused native speed tier is established. Do not assign new native tier constants from these fits.','unresolved':['Exact native per-tier angular speeds and whether the first upgrade intentionally changes angular speed.','Later multi-head periods/counts outside this bounded first-upgrade measurement; higher-order pattern aliasing requires independent continuous evidence.','Source playback scaling/edits versus native game-clock time.','Native implementation fidelity across all supported character kits, devices and frame rates.'],'review_evidence':{'starter_decoded_cache_frames':51,'starter_decoded_cache_pts_range_s':[5.031744,6.594956],'post_decoded_cache_frames':84,'post_decoded_cache_pts_range_s':[14.411867,17.184400],'published_consecutive_frames':28,'published_consecutive_pts_range_s':[14.411867,15.311700],'frame_sequence_method':'Consecutive source frames arranged as timestamped contact sheets and selected close-ups; not a claim of uninterrupted video playback or audio listening.','excluded_or_corrected_points':'All retained in measurement-inputs.json, including frame70/73 revision history.'}}

def verify_video(inp,video,out):
    from PIL import Image
    h=hashlib.sha256()
    with open(video,'rb') as f:
        for b in iter(lambda:f.read(1024*1024),b''):h.update(b)
    if h.hexdigest()!=inp['source_B']['sha256']:raise ValueError('Source B SHA256 mismatch')
    data=json.loads(subprocess.check_output(['ffprobe','-v','error','-select_streams','v:0','-show_frames','-show_entries','frame=best_effort_timestamp_time','-of','json',str(video)]))['frames']
    pts=[]
    for key in ('starter','short_post_same_head_hypothesis','long_post_threefold_pattern'):pts.extend(inp[key])
    selected=sorted({q['source_decode_index'] for q in pts})
    for q in pts:
        assert abs(float(data[q['source_decode_index']]['best_effort_timestamp_time'])-q['pts_s'])<0.0000011
    out.mkdir(parents=True,exist_ok=True)
    expr='+'.join(f'eq(n\\,{n})' for n in selected)
    subprocess.run(['ffmpeg','-v','error','-i',str(video),'-vf',f'select={expr},crop=740:760:170:920','-vsync','0','-y',str(out/'selected-%04d.png')],check=True)
    paths={idx:out/f'selected-{j+1:04}.png' for j,idx in enumerate(selected)}
    for q in pts:
        ar=np.asarray(Image.open(paths[q['source_decode_index']]).convert('RGB')).astype(float);x0,y0,x1,y1=q['roi_xyxy'];z=ar[y0:y1,x0:x1];m=(z.max(2)-z.min(2)<42)&(z.mean(2)>40)&(z.mean(2)<175);y,x=np.where(m);xy=np.array([x.mean()+x0,y.mean()+y0]);assert np.max(np.abs(xy-np.array(q['centroid_xy'])))<1e-6,(q,xy.tolist())
    return {'video_sha256_verified':True,'selected_pts_verified':True,'roi_centroids_reproduced':True,'unique_selected_frames':len(selected),'output_directory':str(out)}

if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('--inputs',type=Path,default=Path(__file__).with_name('measurement-inputs.json'));ap.add_argument('--output',type=Path);ap.add_argument('--video-b',type=Path);ap.add_argument('--frames-dir',type=Path);args=ap.parse_args()
    inp=json.loads(args.inputs.read_text());result=compute(inp)
    if args.video_b:
        if args.frames_dir is None:ap.error('--frames-dir required with --video-b')
        result['reproduction_verification']=verify_video(inp,args.video_b,args.frames_dir)
    if args.output:args.output.write_text(json.dumps(result,indent=2,allow_nan=False)+'\n')
    else:print(json.dumps(result,indent=2,allow_nan=False))

from pathlib import Path
import hashlib,json,sys,subprocess
p=Path(sys.argv[1])
r=json.loads((p/'fold-and-return.json').read_text())
log=r['layout_samples']
states=r['folds']
types=[i['event'] for i in r['events']]
shot=p/'fold-and-return.mp4'
probe=json.loads(subprocess.check_output(['ffprobe','-v','error','-count_frames','-select_streams','v:0','-show_entries','stream=codec_name,nb_read_frames,width,height,avg_frame_rate,duration','-of','json',str(shot)]))['streams'][0]
kept=[]
for s in states:
 kept.append(s['released'] and s['stray_drag_ignored'] and s['initial_touch']==s['new_touch']==0 and s['focus_before']==s['focus_after']=='Defending' and s['threat'] and s['zoom']==2)
actual=[x['raster'] for i,x in enumerate(log) if i==0 or x['raster']!=log[i-1]['raster']]
active=[x for x,y in zip(log,r['rows']) if y[2] in (1,2)]
checks={'all_rendered_frames_decode':int(probe['nb_read_frames'])==r['frames']==len(log),'all_three_resizes_release_pointer_and_retain_focus':len(kept)==3 and all(kept),
 'default_large_return_plus_wide_sequence':actual==['(450, 800)','(600, 600)','(800, 450)','(450, 800)'],
 'safe_margin_contains_every_sampled_painted_control':all(not x['outside_safe'] for x in log),
 'simultaneous_active_threat_quarry_and_lead_inside_playable_area':bool(active) and all(not x['subject_occlusion'][s] for x in active for s in ['lead','quarry','wolf']),
 'clear_playfield_dock_closed':all(x['tab']=='' for x in log),'two_bites_and_three_stone_impacts':types.count('impact_stone')==3 and types.count('player_hurt')==2,
 'access_modes_retained':all(r['settings'].get(k) for k in ['large_ui','reduced_motion','captions'])}
result={'sha256':hashlib.sha256(shot.read_bytes()).hexdigest(),'media':probe,
 'presentation':'Original raster centered on a constant 800x800 matte. Resizing never scales or crops captured pixels. Native X11 window resize, not a physical folding-device benchmark.',
 'checks':checks,'resizes':states,'layouts_in_order':actual,'delta_violations':[x for x in active if any(x['subject_occlusion'][s] for s in ['lead','quarry','wolf'])]}
(p/'Fold-verification.json').write_text(json.dumps(result,indent=2)+'\n')
print(checks)

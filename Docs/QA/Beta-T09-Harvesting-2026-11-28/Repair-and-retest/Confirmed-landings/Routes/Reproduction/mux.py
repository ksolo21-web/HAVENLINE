from pathlib import Path
from collections import Counter
import hashlib,json,subprocess as sp,sys,os,gzip,math
import numpy as np
from PIL import Image,ImageDraw
from io import BytesIO
d=Path(sys.argv[1]);case=d.name;name=('South-forest-to-warehouse' if case=='south' else 'East-ore-to-warehouse')
art=d.parent/'For-Alfred'/case;art.mkdir(exist_ok=True,parents=True)
read=lambda p: json.loads(p.read_text())
write=lambda p,data: p.write_text(json.dumps(data,indent=2)+'\n')
def call(argv): return sp.check_output(argv)
def ff(*args):return call(['ffmpeg','-y','-v','error','-threads','2',*map(str,args)])
def probe(file):return json.loads(call(['ffprobe','-v','error','-count_frames','-show_format','-show_streams','-of','json',str(file)]))
def hashfile(p):
 with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
raw=d/'Native.avi';r=read(d/'Route.json');score=read(d/'Route-checks.json');original=probe(raw);write(art/'Native-ffprobe.json',original)
v,a=[next(s for s in original['streams'] if s['codec_type']==t) for t in ('video','audio')]
assert v['codec_name']=='mjpeg' and a['codec_name'].startswith('pcm_') and int(a['channels'])==2 and v['r_frame_rate']=='30/1'
rate=int(a['sample_rate']);start=r['first_frame']+1;end=r['last_frame'];num=end-start
assert num>300 and int(v['nb_read_frames'])>end
chapter=[]
for e in r['labels']:
 frame=max(0,e['movie_process']-start)
 if frame>=num:continue
 if chapter and chapter[-1][0]==frame:chapter.pop()
 chapter.append((frame,e['step']))
meta=d/'chapters.ffmeta';lines=[';FFMETADATA1']
for i,(n,label) in enumerate(chapter):
 stop=chapter[i+1][0] if i+1<len(chapter) else num
 lines+=['[CHAPTER]','TIMEBASE=1/30',f'START={n}',f'END={stop}','title='+label]
meta.write_text('\n'.join(lines)+'\n')
mp4=art/(name+'.mp4')
ff('-i',raw,'-f','ffmetadata','-i',meta,'-map','0:v:0','-map','0:a:0','-map_metadata','1','-map_chapters','1','-vf',f'trim=start_frame={start}:end_frame={end},setpts=PTS-STARTPTS','-af',f'atrim=start_sample={start*rate//30}:end_sample={end*rate//30},asetpts=PTS-STARTPTS','-r','30','-fps_mode','cfr','-c:v','libx264','-preset','fast','-crf','19','-threads','2','-pix_fmt','yuv420p','-c:a','aac','-b:a','192k','-movflags','+faststart',mp4)
stream=probe(mp4);write(art/'Playback-ffprobe.json',stream)
vv,aa=[next(s for s in stream['streams'] if s['codec_type']==t) for t in ('video','audio')]
assert int(vv['nb_read_frames'])==num and vv['avg_frame_rate']=='30/1' and abs(float(aa['duration'])-num/30)<.003 and abs(float(vv['duration'])-num/30)<.002
ff('-i',mp4,'-f','null','-')
def packets(src):return json.loads(call(['ffprobe','-v','error','-select_streams','v:0','-show_packets','-show_entries','packet=pts_time,pos,size,data_hash','-show_data_hash','sha256','-of','json',str(src)]))['packets']
packets_original=packets(raw)
assert len(packets_original)==int(v['nb_read_frames'])
native=art/'Native-originals';native.mkdir(exist_ok=True)
# Preserve all original component JPEG packets, in order, including the setup/teardown outside the public interval.
ff('-i',raw,'-map','0:v:0','-map','0:a:0','-c','copy','-f','segment','-segment_time','7','-reset_timestamps','1','-segment_format','matroska',native/'Part-%03d.mkv')
stored=[]
for p in sorted(native.glob('Part-*.mkv')):stored+=packets(p)
assert [x['data_hash'] for x in stored]==[x['data_hash'] for x in packets_original]
fmt=lambda src:np.frombuffer(ff('-i',src,'-map','0:a:0','-f','s16le','pipe:1'),'<i2').reshape(-1,2)
original_pcm=fmt(raw)
piece_pcm=[fmt(p) for p in sorted(native.glob('Part-*.mkv'))]
assert np.array_equal(original_pcm,np.concatenate(piece_pcm,axis=0))
encoded_pcm=fmt(mp4)
ref=original_pcm[start*rate//30:end*rate//30]
corr=[float(np.corrcoef(ref[:,i],encoded_pcm[:len(ref),i])[0,1]) for i in (0,1)];assert min(corr)>.985
native_sha=[{'original_frame':i,'source_jpeg_sha256':x['data_hash'],'playback_frame':i-start if start<=i<end else None} for i,x in enumerate(packets_original)]
with gzip.open(native/'Frame-packet-manifest.json.gz','wt') as f:json.dump(native_sha,f)
proof={'source':read(d/'Source-after.json'),'full_native_frames':len(stored),'all_native_frame_packets_preserved_in_order':True,'all_native_stereo_pcm_samples_preserved':True,'source_pcm_sha256':hashlib.sha256(original_pcm.tobytes()).hexdigest(),'mp4_sha256':hashfile(mp4),'original_avi_sha256':hashfile(raw),'camera':'production scene default orthographic follow throughout','raster':[vv['width'],vv['height']],'video_fps':vv['avg_frame_rate'],'simulated_physics_hz':60,'native_audio_hz':rate,'stereo':True,'duration_seconds':num/30,'whole_native_first_kept':start,'whole_native_end_exclusive':end,'contiguous_kept_frames':num,'cue_time_convention':'Render interval start, 30 frames/s. Native source audio is not shifted relative to the corresponding native video packets.','mp4_stereo_correlation':corr,'archive':[{ 'file':p.name,'size':p.stat().st_size,'sha256':hashfile(p)} for p in sorted(native.glob('*.mkv'))],'chapters':chapter}
blocks=ref[:len(ref)//(rate//10)*(rate//10)].reshape(-1,rate//10,2).astype(float)
levels=np.mean(blocks*blocks,axis=(1,2))**.5
proof['PCM_100ms_blocks']={'count':len(levels),'quiet_below_3_pcm_counts':int((levels<3).sum()),'minimum_rms_pcm_counts':float(levels.min()),'median_rms_pcm_counts':float(np.median(levels)),'maximum_rms_pcm_counts':float(levels.max())}
proof['retained_native_s16le_sha256']=hashlib.sha256(ref.tobytes()).hexdigest()
prior_record=Path('/dev/shm/t09-guidance-listening')/(case+'-source.json')
prior_flac=prior_record.with_name(case+'-master.flac')
if prior_record.is_file() and prior_flac.is_file():
 prior=fmt(prior_flac)
 old_meta=read(prior_record)
 compare={'previous_commit':old_meta['commit'],'previous_flac_sha256':hashfile(prior_flac),'previous_samples_per_channel':int(prior.shape[0]),'current_samples_per_channel':int(ref.shape[0]),'identical_samples':bool(np.array_equal(ref,prior))}
 if ref.shape==prior.shape:
  diff=ref.astype('int32')-prior.astype('int32')
  compare.update({'different_sample_values':int(np.count_nonzero(diff)),'maximum_pcm_difference':int(np.max(np.abs(diff))),'rms_pcm_difference':float(np.mean(diff.astype(float)**2)**.5)})
 proof['independently_rendered_43bb_soundtrack_comparison']=compare
write(art/'AV-and-native-originals.json',proof)
# Actual native stills at the observed event timings for formal review.
stills=art/'Original-frames';stills.mkdir(exist_ok=True)
timeline=[]
def pick(label,src_idx):
 n=min(end-1,max(start,int(src_idx)))
 if any(x['native_frame']==n for x in timeline):return
 jpg=stills/(f'{n:05d}-'+''.join(c if c.isalnum() or c in ' -' else '_' for c in label).strip().replace(' ','-')+'.jpg')
 pack=packets_original[n]
 with raw.open('rb') as source_file:
  source_file.seek(int(pack['pos'])); packet=source_file.read(int(pack['size']))
 assert packet.startswith(bytes.fromhex('ffd8')) and 'SHA256:'+hashlib.sha256(packet).hexdigest()==pack['data_hash']
 jpg.write_bytes(packet)
 timeline.append({'view':label,'native_frame':n,'movie_frame':n-start,'seconds':(n-start)/30,'file':str(jpg.relative_to(art))})
pick('Approach',start+4)
probes={'Warning':lambda x:x['visible_warning'],'Hit and warning':lambda x:x['damage'] and x['visible_warning'],'Harvest work':lambda x:'Work ' in x['step'],'Empty source':lambda x:any(v[1] in ('mined','credited') for v in x['source_status'].values()),'Recovered source':lambda x:'Carry ' in x['step'] and any(v[0] and v[1] not in ('mined','credited','falling','unloaded') for v in x['source_status'].values()),'Worn load':lambda x:all(x['cargo'][k]>0 for k in (('wood','stone') if case=='south' else ('metal','fuel'))) and x['tab']=='','Pack detail':lambda x:x['tab']=='Pack','Gate threshold':lambda x:x['step'].startswith('Cross open') and x['inside'],'Receiver in flight':lambda x: x['transfers']>0 and x['inside'],'Banked detail':lambda x:x['tab']=='Storage','Settled shelf':lambda x:x['step']=='Read Storage quantities' and x['tab']=='' and x['cutaway']}
probes.update({
 'Actual attack warning':lambda x:x.get('attackers',0)>0 and x.get('warning')=='Wolf attacking',
 'Landed typed pickup':lambda x:x.get('pickup_spoken','').startswith('Pack +') and x.get('feedback_header_visible'),
 'Landed pickup with optional choice':lambda x:x.get('pickup_spoken','').startswith('Pack +') and x.get('choice_visible'),
 'Unloading partial shelf receipt':lambda x:x['objective'].startswith('Unloading ·') and x.get('deposit_flights',0)>0,
 'Settled exact typed shelf receipt':lambda x:x['objective'].startswith('Delivered ·'),

 'Field cargo choice before Pack': lambda x:x.get('choice_visible') and not x.get('tab') and 'Read Pack' not in x['step'],
 'Optional next action beside accepted contact':lambda x:x.get('choice_contact',{}).get('on_screen') and not x['choice_contact']['obscured'],
 'Pack before continuing to quarry':lambda x:x.get('tab')=='Pack' and 'continuing' in x['step'],
 'Continue gathering after Pack':lambda x:'Keep gathering' in x['step'],
 'Entered camp with orbit parked':lambda x:x.get('area_cue')=='IN CAMP' and x['inside'] and not x['orbit_active'],
})
for label,test in probes.items():
 rows=[x for x in r['samples'] if test(x)]
 if rows:
  chosen=rows[0] if label in ('Actual attack warning','Landed typed pickup','Landed pickup with optional choice','Unloading partial shelf receipt','Settled exact typed shelf receipt') else rows[len(rows)//2]
  pick(label,chosen['movie_process'])
for source,u in r['return_ticks'].items():
 for phase,key in [('Empty','empty'),('Return','returned')]:
  i=min(range(len(r['samples'])),key=lambda i:abs(r['samples'][i]['tick']-u[key]-5));pick(phase+' '+source,r['samples'][i]['movie_process'])
tracked=('metal','fuel') if case=='east' else ('wood','stone')
for sid,window in r['return_ticks'].items():
 hits=[e for e in r['source_impact_timeline'] if e['record'].get('source_id')==sid and e['record']['event'].startswith('impact_') and e['tick']<=window['empty']]
 for idx,e in enumerate(hits,1):pick(f"{sid} strike {idx}",e['movie_process'])
for text in (('Mine metal ore','Mining metal ore','Salvage fuel · stop moving') if case=='east' else ('Chop wood','Chopping wood','Mine stone','Mining stone','Move closer to chop wood')):
 matching=[x for x in r['samples'] if x['objective']==text]
 if matching:
  # Prefer a frame inside the initial sustained run, away from the HUD transition boundary.
  first=matching[0]; segment=[x for i,x in enumerate(matching[:5]) if x['tick']==first['tick']+i*2]
  x=segment[-1];pick('HUD '+text+' '+x['world_action'].get('id',''),x['movie_process'])
for k in tracked:
 for destination in ('carry','storage'):
  landings=[e for e in r['physical_landings'] if e['kind']==k and e['destination']==destination]
  if landings:pick(f"{k} lands at {destination}",landings[-1]['process']+1)
if case=='east':
 hit=next(e for e in r['source_impact_timeline'] if e['record']['event']=='pry_fuel');pick('Fuel crate pry',hit['movie_process'])
pick('Final warehouse overview',end-2);timeline.sort(key=lambda x:x['native_frame']);write(art/'Keyframes.json',timeline)
cols=4;w=320;h=194
canvas=Image.new('RGB',(cols*w,math.ceil(len(timeline)/cols)*h),'#202631');draw=ImageDraw.Draw(canvas)
for i,row in enumerate(timeline):
 image=Image.open(art/row['file']);image.thumbnail((w,170));x=i%cols*w;y=i//cols*h;canvas.paste(image,(x,y));draw.text((x+4,y+171),f"{row['seconds']:.2f}s  {row['view']}")
canvas.save(art/'Journey-board.jpg',quality=88)
for f in ['Route-checks.json','Source-before.json','Source-after.json','Engine.log','Recorded-controller.gd','input_audit_probe.gd','Native-inputs.json','Timed-feedback.json']:
 (art/f).write_bytes((d/f).read_bytes())
with gzip.open(art/'Every-render-interval.json.gz','wt') as out:json.dump(r,out,separators=(',',':'))
print(json.dumps({k:proof[k] for k in ['duration_seconds','contiguous_kept_frames','mp4_stereo_correlation']}))

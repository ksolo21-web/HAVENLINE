from pathlib import Path
import json,subprocess,hashlib,sys
p=Path(__file__).parent
rev='e5c35e7016299fb186a90b8b63fde63acfd25a30'
base=Path('/dev/shm/t09-c4-contact/route')/rev
for case in sys.argv[1:]:
 assert case in ['east','south']
 info=json.loads((base/'For-Alfred'/case/'AV-and-native-originals.json').read_bytes())
 assert info['source']['commit']==rev and info['all_native_stereo_pcm_samples_preserved']
 start=info['whole_native_first_kept']*info['native_audio_hz']//30
 end=info['whole_native_end_exclusive']*info['native_audio_hz']//30
 f=p/(case+'-master.flac')
 subprocess.run(['ffmpeg','-v','error','-y','-i',str(base/case/'Native.avi'),'-map','0:a:0','-af',f'atrim=start_sample={start}:end_sample={end},asetpts=PTS-STARTPTS','-c:a','flac',str(f)],check=True)
 (p/(case+'-source.json')).write_text(json.dumps({'commit':rev,'native_original_sha256':info['original_avi_sha256'],'source_master_pcm_sha256':info['source_pcm_sha256'],'file_sha256':hashlib.sha256(f.read_bytes()).hexdigest(),'audio_hz':info['native_audio_hz'],'first_sample':start,'end_exclusive':end,'stereo':True,'level_changed':False,'seconds':info['duration_seconds']},indent=2)+'\n')

 original=Path('/dev/shm/t09-guidance-listening')/(case+'-master.flac')
 def pcm_digest(file):
  cmd=['ffmpeg','-v','error','-i',str(file),'-map','0:a:0','-c:a','pcm_s32le','-f','s32le','pipe:1']
  proc=subprocess.Popen(cmd,stdout=subprocess.PIPE)
  with proc.stdout as stream:result=hashlib.file_digest(stream,'sha256').hexdigest()
  assert proc.wait()==0
  return result
 comparison={'case':case,'gameplay_revision':rev,'previously_listened_revision':'43bb3ba45977c79d8ef5c45f04ae8574529125ba','format':'48 kHz two-channel signed 32-bit little-endian, decoded without scaling or filtering','current_sha256':pcm_digest(f),'listened_sha256':pcm_digest(original)}
 comparison['identical']=comparison['current_sha256']==comparison['listened_sha256']
 (p/(case+'-pcm-comparison.json')).write_text(json.dumps(comparison,indent=2)+'\n')
 print(case,comparison['identical'])

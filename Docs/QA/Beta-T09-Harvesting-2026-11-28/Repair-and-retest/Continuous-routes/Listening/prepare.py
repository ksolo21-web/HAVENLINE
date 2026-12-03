from pathlib import Path
import json,subprocess,hashlib,sys
p=Path(__file__).parent
rev='c9f14d268c480e4f07e519877b90e1c7fa20768f'
base=Path('/dev/shm/t09-earned-c4')/rev
for case in sys.argv[1:]:
 assert case in ['east','south']
 info=json.loads((base/'For-Alfred'/case/'AV-and-native-originals.json').read_bytes())
 assert info['source']['commit']==rev and info['all_native_stereo_pcm_samples_preserved']
 start=info['whole_native_first_kept']*info['native_audio_hz']//30
 end=info['whole_native_end_exclusive']*info['native_audio_hz']//30
 f=p/(case+'-master.flac')
 subprocess.run(['ffmpeg','-v','error','-y','-i',str(base/case/'Native.avi'),'-map','0:a:0','-af',f'atrim=start_sample={start}:end_sample={end},asetpts=PTS-STARTPTS','-c:a','flac',str(f)],check=True)
 (p/(case+'-source.json')).write_text(json.dumps({'commit':rev,'native_original_sha256':info['original_avi_sha256'],'source_master_pcm_sha256':info['source_pcm_sha256'],'file_sha256':hashlib.sha256(f.read_bytes()).hexdigest(),'audio_hz':info['native_audio_hz'],'first_sample':start,'end_exclusive':end,'stereo':True,'level_changed':False,'seconds':info['duration_seconds']},indent=2)+'\n')

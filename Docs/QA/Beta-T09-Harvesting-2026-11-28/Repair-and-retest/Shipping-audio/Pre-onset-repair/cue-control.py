from pathlib import Path
import json, subprocess, wave, io, hashlib
import numpy as np
import blind
src=Path('/dev/shm/t09-fuel-audio/qualified-9bd3b7b5/Fuel-stems/drop_fuel.flac')
a=np.frombuffer(subprocess.check_output(['ffmpeg','-v','error','-i',str(src),'-ac','1','-ar','16000','-f','f32le','-']),np.float32)
start=max(0,int(np.flatnonzero(abs(a)>.001)[0])-3000)
single=a[start:start+16000].copy(); single*=.45/max(abs(single))
order=[('silent_then_can',np.r_[np.zeros(18000),single]),('can_then_silent',np.r_[single,np.zeros(18000)])]
r=[]
for name,track in order:
 w=io.BytesIO()
 with wave.open(w,'wb') as f:
  f.setparams((1,2,16000,0,'NONE','NONE')); f.writeframes(np.rint(track*32767).astype('<i2'))
 b=w.getvalue();q='Listen to both halves of this recording. Which half contains a foreground sound: first, second, both, or neither? Describe the sound briefly.'
 out=blind.review(b,q)
 r.append({'calibration_case':name,'pcm_sha256':hashlib.sha256(b).hexdigest(),'response':out,'raw_16k_mono':True})
 Path('/dev/shm/t09-listen/foley-positive-controls.json').write_text(json.dumps(r,indent=2))
 print(name,out,flush=True)

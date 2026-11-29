"""Blind paired game-mix listening, with one negative control. All gains are shared."""
from pathlib import Path
import sys,json,subprocess as sp,hashlib,time,random,io,wave
import numpy as np
import blind
d=Path(__file__).parent
src=Path(sys.argv[1])
def read(name):
 raw=sp.check_output(['ffmpeg','-nostdin','-v','error','-i',str(src/(name+'.flac')),'-ar','44100','-ac','2','-f','f32le','-'])
 return np.frombuffer(raw,dtype='<f4').reshape(-1,2)
master=read('Output')
rng=random.Random(28395)
rows=[]
for index,event in enumerate(['drop_fuel','zero','pry_fuel','deposit_fuel']):
 eff=read('pry_fuel' if event=='zero' else event)
 nz=np.flatnonzero(np.max(np.abs(eff),axis=1)>0.0001)
 assert len(nz)
 # Master limiter look-ahead was measured against the independently summed buses.
 start=max(0,nz[0]+90-8269)
 end=min(len(master),start+44100)
 with_effect=master[start:end].copy()
 aligned=np.zeros_like(master)
 aligned[90:]=eff[:len(master)-90]
 without=with_effect.copy() if event=='zero' else with_effect-aligned[start:end]
 order=rng.choice([True,False])
 a,b=(with_effect,without) if order else (without,with_effect)
 span=np.concatenate((np.zeros((6615,2)),a,np.zeros((26460,2)),b,np.zeros((6615,2))))
 raw=np.round(np.clip(span,-1,1)*32767).astype('<i2').tobytes();buf=io.BytesIO()
 with wave.open(buf,'wb') as f:
  f.setparams((2,2,44100,0,'NONE','NONE'));f.writeframes(raw)
 w=blind.wav(buf.getvalue());q='Listen to these two one-second intervals, separated by a pause. They share the same underlying game music and ambience. Does either interval contain an additional foreground sound compared to the other? Choose first, second, neither, or unsure, and briefly describe the sound you heard. Do not guess.'
 ans=blind.review(w,q)
 rows.append({'event':event,'correct':'neither' if event=='zero' else 'first' if order else 'second','raw_response':ans,'pcm_sha256':hashlib.sha256(w).hexdigest(),'source_master_sha256':hashlib.sha256((src/'Output.flac').read_bytes()).hexdigest(),'source_first_frame':int(start)})
 (d/'paired-listening.json').write_text(json.dumps({'model':'Qwen2.5-Omni-3B','prompt':q,'rows':rows},indent=2))
 print(index,ans,flush=True)

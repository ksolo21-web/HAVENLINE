"""Locate three harvested fuel sounds in a fresh full game mix, without game-event hints."""
from pathlib import Path
import json, subprocess, hashlib
import numpy as np
from scipy import signal
here=Path(__file__).parent
base=Path('/dev/shm/t09-fuel-audio')
old=base/'qualified-583158e4'
new=base/'qualified-9bd3b7b5'
rate=16000; hop=128; win=512
# Triangular perceptual-frequency bands cover common small speaker playback.
hertz=lambda m:700*np.expm1(m/1127)
points=hertz(np.linspace(1127*np.log1p(250/700),1127*np.log1p(5400/700),32))
freq=np.fft.rfftfreq(win,1/rate)
filters=np.array([np.maximum(0,np.minimum((freq-l)/(c-l),(r-freq)/(r-c))) for l,c,r in zip(points,points[1:],points[2:])])
filters=filters/np.maximum(1,filters.sum(axis=1))[:,None]
def load(path):
 raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(path),'-ac','1','-ar',str(rate),'-f','f32le','-'])
 return np.frombuffer(raw,'<f4')
def features(w):
 frames=np.lib.stride_tricks.sliding_window_view(w,win)[::hop]
 return (np.abs(np.fft.rfft(frames*np.hanning(win),axis=-1))**2)@filters.T
def scan(target):
 spec=features(load(target));noise=np.maximum(np.percentile(spec,60,axis=0),.00001)
 sig=np.log1p(spec/noise)
 # Spectral flux prevents steady tones from matching a textured transient.
 sig=np.diff(sig,axis=0,prepend=sig[:1])
 out={}
 for name in ['pry_fuel','drop_fuel','deposit_fuel']:
  w=load(old/'Fuel-stems'/(name+'.flac')); start=int(np.flatnonzero(np.abs(w)>.001)[0])
  start=max(0,start-win);t=features(w[start:start+int(rate*.32)])
  t=np.log1p(t/noise);t=np.diff(t,axis=0,prepend=t[:1]);k=len(t)
  windows=np.lib.stride_tricks.sliding_window_view(sig,k,axis=0).transpose(0,2,1)
  numerator=np.einsum('ijk,jk->i',windows,t)
  scores=numerator/np.maximum(.0001,np.linalg.norm(windows,axis=(1,2))*np.linalg.norm(t))
  i=int(np.argmax(scores))
  out[name]={'predicted_onset_seconds':round((i*hop+win)/rate,4),'score':round(float(scores[i]),4),'median':round(float(np.median(scores)),4)}
 return out
found=scan(new/'Fuel-gameplay.ogg')
negative=scan(new/'Field-gameplay.ogg')
# Open event truth only after predictions have been made. Audio contains the master bus delay.
ledger=json.loads((new/'Fuel-stems/masking.json').read_text())
for k,x in found.items():
 truth=(ledger['rows'][k]['signal_onset']+ledger['delay_samples'])/44100
 x['marker_onset_seconds']=round(truth,4);x['error_ms']=round(1000*abs(x['predicted_onset_seconds']-truth),1)
report={'method':'Acquire templates from an earlier independent route. Exhaustively compare first differences of whitened log-power in 30 triangular perceptual-frequency bands. Only after prediction, open the test run timing ledger. The control clip contains natural wood and stone work without fuel events. Filter uses one 32ms analysis window and an 8ms hop. This is a recognition diagnostic, without a subjective quality score.','test_signal':'Final stereo OGG downmixed to mono and 16 kHz','test_sha256':hashlib.sha256((new/'Fuel-gameplay.ogg').read_bytes()).hexdigest(),'fuel_route':found,'field_negative_control_maxima':negative}
(here/'auditory-template-results.json').write_text(json.dumps(report,indent=2))
print(found,negative)

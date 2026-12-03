from pathlib import Path
import sys,json,subprocess,hashlib,shutil
p=Path(__file__).parent
r=Path('/dev/shm/t09-listen')
sys.path.insert(0,str(r))
import blind
already=json.loads((r/'guidance-routes.json').read_text())
proofs={k:json.loads((p/(k+'-pcm-comparison.json')).read_text()) for k in ['south','east']}
labels={'south':'p','east':'q'}
args=[]
for k,v in proofs.items():
 if not v['identical']:args.extend([labels[k],str(p/(k+'-master.flac'))])
if args:
 subprocess.run(['bash',str(r/'final-session-long.sh'),'wolf-frozen-routes',*args],check=True)
 current=json.loads((r/'wolf-frozen-routes.json').read_text())
 shutil.copyfile(r/'wolf-frozen-routes.json',p/'Fresh-audition.json')
else:current={'responses':[]}
notes=[]
for k,v in proofs.items():
 source=already if v['identical'] else current
 raw=next(row for row in source['responses'] if row['clip']==labels[k])
 wav=blind.wav((p/(k+'-master.flac')).read_bytes())
 assert hashlib.sha256(wav).hexdigest()==raw['wav_sha256']
 notes.append(dict(route=k,**raw,audition='Previously heard identical waveform' if v['identical'] else 'Fresh audition of this candidate'))
doc={'model':already['model'],'input':already['input'],'question':already['question'],'candidate':'3083f56e7a578038b0fa2c36a3ba404a65e930dd','responses':notes}
(p/'Listening-results.json').write_text(json.dumps(doc,indent=2)+'\n')
print([(n['route'],n['audition']) for n in notes])

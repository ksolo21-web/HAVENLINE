import wave,io,hashlib,json,sys,urllib.request,subprocess as sp,base64,os,random
from pathlib import Path
d=Path(__file__).parent
def cmd(args, inp=None):return sp.check_output(args,input=inp)
def wav(b=None,fx=None):
 args=['ffmpeg','-nostdin','-loglevel','error']
 if fx:args+=['-f','lavfi','-i',fx]
 else:args+=['-i','pipe:0']
 pcm=cmd(args+['-ar','16000','-ac','1','-c:a','pcm_s16le','-f','s16le','pipe:1'],b)
 out=io.BytesIO()
 with wave.open(out,'wb') as w:
  w.setparams((1,2,16000,0,'NONE','NONE'));w.writeframes(pcm)
 return out.getvalue()
def getblob(sha):
 r=json.loads(cmd(['gh','api','repos/ksolo21-web/HAVENLINE/git/blobs/'+sha]));b=base64.b64decode(r['content'])
 assert hashlib.sha1(f'blob {len(b)}\0'.encode()+b).hexdigest()==sha
 return b
def review(b,ask):
 inp={'messages':[{'role':'user','content':[{'type':'input_audio','input_audio':{'data':base64.b64encode(b).decode(),'format':'wav'}},{'type':'text','text':ask}]}],'temperature':0,'seed':404,'max_tokens':120}
 r=urllib.request.Request('http://127.0.0.1:18094/v1/chat/completions',data=json.dumps(inp).encode(),headers={'Content-Type':'application/json'})
 try:ans=json.load(urllib.request.urlopen(r,timeout=500))
 except urllib.error.HTTPError as e:print(e.read().decode());raise
 return ans['choices'][0]['message']['content']
def run(items,out,question):
 rows=[]
 for label,b in items:
  ans=review(b,question)
  rows.append({'clip':label,'wav_sha256':hashlib.sha256(b).hexdigest(),'response':ans})
  print(label,ans,flush=True)
  (d/out).write_text(json.dumps({'input':'mono 16 kHz PCM','model':'Qwen2.5-Omni-3B','question':question,'responses':rows},indent=2))
if __name__=='__main__':
 if sys.argv[1]=='calibrate':
  items=[('tone',wav(fx='sine=frequency=600:duration=2')),('speech',wav(fx="flite=text='Purple lanterns beside a frozen river':voice=slt")),('silence',wav(fx='anullsrc=r=16000:cl=mono:d=2'))]
  run(items,'calibrate.json','What do you hear in this audio? If there are spoken words, transcribe them. If the audio is silent, say so. Be brief.')
 else:
  items=[]
  for label,path in zip(sys.argv[2::2],sys.argv[3::2]):
   b=Path(path).read_bytes() if '/' in path else getblob(path)
   items.append((label,wav(b)))
  random.Random(9832).shuffle(items)
  run(items,sys.argv[1]+'.json','Listen to this entire recording. Describe what you actually hear over time: background, foreground sounds, changes, any harsh distortion, and anything difficult to distinguish. Give an honest short listening note. Avoid guesses about any visuals or unrecognizable objects.')

import os,struct,io,subprocess as sp,hashlib,threading,concurrent.futures,time,json,sys,urllib.request
from pathlib import Path
base=Path(__file__).parent
dir='/home/agent/.cache/havenline-t01-qwen35/runtime/llama-b10809'
llm='https://huggingface.co/unsloth/Qwen2.5-Omni-3B-GGUF/resolve/main/Qwen2.5-Omni-3B-Q3_K_M.gguf'
mm='https://huggingface.co/ggml-org/Qwen2.5-Omni-3B-GGUF/resolve/75f1b73b657a50f5092502799457ccb4a4a1f9df/mmproj-Qwen2.5-Omni-3B-Q8_0.gguf'
def read(url,start,end):
 for n in range(5):
  try:
   req=urllib.request.Request(f'{url}?t09range={start}-{end}',headers={'Range':f'bytes={start}-{end}'})
   with urllib.request.urlopen(req,timeout=60) as r:
    assert r.status==206 and r.headers['Content-Range'].startswith(f'bytes {start}-{end}/'),(r.status,r.headers)
    b=r.read(end-start+2)
    assert len(b)==end-start+1
    return b
  except Exception as ex:
   if n==4:raise
   time.sleep(1+n)
def fill(fd,url,start,end,offset=0):
 step=8*1024*1024
 def chunk(x):
  b=read(url,x,min(end,x+step)-1)
  assert os.pwrite(fd,b,x-start+offset)==len(b)
 with concurrent.futures.ThreadPoolExecutor(5) as ex:
  for _ in ex.map(chunk,range(start,end,step)):pass
def projector():
 blob=read(mm,0,262143)
 f=io.BytesIO(blob)
 assert f.read(4)==b'GGUF'
 def num(fmt):return struct.unpack('<'+fmt,f.read(struct.calcsize('<'+fmt)))[0]
 def string():return f.read(num('Q')).decode()
 version,count,nkv=num('I'),num('Q'),num('Q')
 def val(t):
  if t==8:return string()
  if t==9:
   tt,n=num('I'),num('Q')
   return [val(tt) for _ in range(n)]
  return num(['B','b','H','h','I','i','f','?','','','Q','q','d'][t])
 meta=bytearray()
 for _ in range(nkv):
  start=f.tell();key=string();typ=num('I');value=val(typ);data=blob[start:f.tell()]
  if key=='clip.has_vision_encoder': assert typ==7; data=data[:-1]+b'\0'
  meta+=data
 ts=[]
 for _ in range(count):
  start=f.tell();name=string();nd=num('I');dims=[num('Q') for x in range(nd)];typ=num('I');off=num('Q');ts.append((name,off,blob[start:f.tell()]))
 data0=(f.tell()+31)//32*32
 ordered=sorted(ts,key=lambda r:r[1])
 sizes={r[0]:((ordered[i+1][1] if i+1<len(ordered) else 1538031328-data0)-r[1]) for i,r in enumerate(ordered)}
 audio=[r for r in ordered if r[0].startswith(('a.','mm.a.'))]
 end=0; records=[]; spans=[]
 for name,off,rec in audio:
  records.append(rec[:-8]+struct.pack('<Q',end))
  length=sizes[name]
  if spans and spans[-1][1]==off:spans[-1][1]+=length
  else:spans.append([off,off+length,end])
  end+=length
 header=b'GGUF'+struct.pack('<IQQ',version,len(audio),nkv)+meta+b''.join(records)
 headlen=(len(header)+31)//32*32
 fd=os.memfd_create('t09-audio-projector');os.pwrite(fd,header,0)
 print('audio-only projector',len(audio),'tensors, bytes',end,'spans',spans,flush=True)
 for low,high,out in spans:fill(fd,mm,data0+low,data0+high,headlen+out)
 return fd
proj=projector()
lm=os.memfd_create('t09-omni-3b-q3')
fill(lm,llm,0,1724178464)
with os.fdopen(os.dup(lm),'rb') as fp: assert hashlib.file_digest(fp,'sha256').hexdigest()=='1feef637afada9419c9d8c001668bf6f371a537c880e658a3e133dc90b996b1f'
print('validated text model; starting audio reviewer',flush=True)
args=[dir+'/llama-server','-m',f'/proc/self/fd/{lm}','--mmproj',f'/proc/self/fd/{proj}','--no-mmproj-offload','--host','127.0.0.1','--port','18094','-c','1536','-ngl','0','-t','3','-b','128','-ub','64','-np','1','--no-warmup']
p=sp.Popen(args,pass_fds=(lm,proj),env=os.environ|{'LD_LIBRARY_PATH':dir})
os.close(lm)
# clip.cpp copies the projector weights into its CPU backend on load.
while p.poll() is None:
 try:
  with urllib.request.urlopen('http://127.0.0.1:18094/health',timeout=1) as r:
   if r.status==200:break
 except Exception:pass
 time.sleep(.15)
if p.poll() is None:
 os.ftruncate(proj,0)
 print('released temporary audio weight source after verified CPU load',flush=True)
os.close(proj)
sys.exit(p.wait())

"""Apply reviewed Godot overrides to an identified playground APK, preserving its remaining game and native payload."""
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sparse_index import apply_overrides
import argparse,re,sys,struct,hashlib,zipfile,shutil,copy,os
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('original',type=Path)
parser.add_argument('overrides',type=Path)
parser.add_argument('output',type=Path)
args=parser.parse_args()
source,overrides,out=args.original,args.overrides,args.output
if out.resolve() in (source.resolve(),overrides.resolve()): parser.error('Output must be a separate file.')
def digest(p):
 with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
assert digest(source)=='7782300ef477c364b4a67a1f5f170f97620ceea166bd7a6b9d29d4de2b61193b'
def replace_length_matched(data,old,new,count):
 x,y=old.encode('utf-16le'),new.encode('utf-16le')
 assert len(x)==len(y) and data.count(x)==count
 return data.replace(x,y)
def manifest(data):
 data=bytearray(replace_length_matched(data,'0.10.1-checkpoint','0.10.3-checkpoint',1))
 pos=8;ids=[];changed=0
 while pos<len(data):
  kind,header,size=struct.unpack_from('<HHI',data,pos)
  if kind==0x0180:ids=list(struct.unpack_from('<'+'I'*((size-header)//4),data,pos+header))
  if kind==0x0102:
   ext=pos+header
   start,step,num=struct.unpack_from('<HHH',data,ext+8)
   for i in range(num):
    attr=ext+start+i*step;name=struct.unpack_from('<I',data,attr+4)[0]
    if name<len(ids) and ids[name]==0x0101021b:
     assert struct.unpack_from('<I',data,attr+16)[0]==11
     struct.pack_into('<I',data,attr+16,13);changed+=1
  assert size>0;pos+=size
 assert changed==1
 return data
with zipfile.ZipFile(source) as apk,zipfile.ZipFile(overrides) as delta,zipfile.ZipFile(out,'w') as target:
 updates={('assets/'+n):delta.read(n) for n in delta.namelist()}
 updates["assets/assets.sparsepck"]=apply_overrides(apk,updates)
 additions=set(updates)-set(apk.namelist())
 allowed={'assets/assets/conveyors/Meshy/fitted/'+k+'.res' for k in ('straight','corner','left_corner','incline')}
 assert additions in (set(),allowed)
 for name in sorted(additions):target.writestr(name,updates[name],compress_type=zipfile.ZIP_DEFLATED)
 for i in apk.infolist():
  if i.filename.startswith('META-INF/') and (i.filename.endswith(('.RSA','.SF','.DSA','.EC')) or i.filename=='META-INF/MANIFEST.MF'):continue
  item=copy.copy(i);item.extra=b''
  with target.open(item,'w') as o:
   if i.filename in updates:o.write(updates[i.filename])
   elif i.filename=='AndroidManifest.xml':o.write(manifest(apk.read(i)))
   else:
    with apk.open(i) as f:shutil.copyfileobj(f,o,1024*1024)

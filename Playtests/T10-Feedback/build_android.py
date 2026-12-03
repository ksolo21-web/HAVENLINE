"""Apply reviewed Godot overrides to an identified playground APK, preserving its remaining game and native payload."""
from pathlib import Path
from sparse_index import apply_overrides
import re,sys,struct,hashlib,zipfile,shutil,copy,os
r=Path(__file__).parent
source=Path(sys.argv[1]);overrides=Path(sys.argv[2]);out=Path(sys.argv[3])
def digest(p):
 with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
assert digest(source)=='7782300ef477c364b4a67a1f5f170f97620ceea166bd7a6b9d29d4de2b61193b'
def replace_length_matched(data,old,new,count):
 x,y=old.encode('utf-16le'),new.encode('utf-16le')
 assert len(x)==len(y) and data.count(x)==count
 return data.replace(x,y)
def manifest(data):
 data=bytearray(replace_length_matched(data,'com.kaleb.havenline.checkpoint10','com.kaleb.havenline.playground10',3))
 data=bytearray(replace_length_matched(data,'0.10.1-checkpoint','0.10.2-playground',1))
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
     struct.pack_into('<I',data,attr+16,12);changed+=1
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
   elif i.filename=='resources.arsc':
    data=apk.read(i);occurrences=data.count('Havenline T10 Test'.encode('utf-16le'));assert occurrences>0
    o.write(replace_length_matched(data,'Havenline T10 Test','Havenline T10 Beta',occurrences))
   else:
    with apk.open(i) as f:shutil.copyfileobj(f,o,1024*1024)

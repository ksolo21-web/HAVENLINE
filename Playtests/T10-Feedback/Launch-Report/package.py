from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED
import copy,struct,shutil
r=Path(__file__).parent
def u32(data,i):return struct.unpack_from('<I',data,i)[0]
def put(data,i,val):struct.pack_into('<I',data,i,val)
def repair(data):
 data=bytearray(data)
 old='0.10.3-playground'.encode('utf-16le');new='0.10.4-diagnostic'.encode('utf-16le')
 assert len(old)==len(new) and data.count(old)==1
 data=data.replace(old,new)
 offset=8
 chunks=[]
 names=[];ns='http://schemas.android.com/apk/res/android'
 alias_changes=version_changes=0
 while offset<len(data):
  kind,h,size=struct.unpack_from('<HHI',data,offset)
  chunk=data[offset:offset+size];offset+=size
  if kind==1:
   count,styles,flags,begin,style_offset=struct.unpack_from('<5I',chunk,8);assert (styles,flags,style_offset)==(0,0,0)
   offsets=list(struct.unpack_from('<%dI'%count,chunk,h))
   strings=bytearray(chunk[begin:])
   for off in offsets:
    n=struct.unpack_from('<H',strings,off)[0];names.append(strings[off+2:off+2+2*n].decode('utf-16le'))
   for name in ['com.kaleb.havenline.diagnostics.LaunchReport',':launchreport']:
    offsets.append(len(strings));names.append(name)
    strings.extend(struct.pack('<H',len(name))+name.encode('utf-16le')+b'\0\0')
   strings+=b'\0'*(-len(strings)%4)
   chunk=chunk[:h]+struct.pack('<%dI'%len(offsets),*offsets)+strings
   put(chunk,4,len(chunk));put(chunk,8,len(offsets));put(chunk,20,h+4*len(offsets))
  elif kind==0x102:
   ext=h;start,step,count=struct.unpack_from('<HHH',chunk,ext+8);attrs=ext+start
   tag=names[u32(chunk,ext+4)]
   if tag=='manifest':
    for i in range(count):
     j=attrs+i*step
     if names[u32(chunk,j+4)]=='versionCode':
      assert u32(chunk,j+16)==13;put(chunk,j+16,14);version_changes+=1
   if tag=='activity-alias':
    for i in range(count):
     j=attrs+i*step
     if names[u32(chunk,j+4)]=='targetActivity':
      assert names[u32(chunk,j+16)]=='com.godot.game.GodotApp'
      newname=names.index('com.kaleb.havenline.diagnostics.LaunchReport')
      put(chunk,j+8,newname);put(chunk,j+16,newname);alias_changes+=1
    activity=bytearray(chunk[:attrs])
    put(activity,ext+4,names.index('activity'));struct.pack_into('<HHHH',activity,ext+12,3,0,0,0)
    def attr(key,raw,typ,value):
     return struct.pack('<IIIHBBI',names.index(ns),names.index(key),raw,8,0,typ,value)
    proc=names.index(':launchreport')
    activity.extend(attr('name',newname,3,newname)+attr('exported',0xffffffff,18,0)+attr('process',proc,3,proc))
    put(activity,4,len(activity));chunks.append(activity)
    chunks.append(struct.pack('<HHIIIII',0x103,16,24,1,0xffffffff,0xffffffff,names.index('activity')))
  chunks.append(chunk)
 assert alias_changes==version_changes==1
 merged=data[:8]+b''.join(chunks);put(merged,4,len(merged));return merged
with ZipFile('/tmp/t10-03-release/patched.apk') as a, ZipFile(r/'unsigned.apk','w') as b:
 for i in a.infolist():
  if i.filename.startswith('META-INF/') and (i.filename.endswith(('.RSA','.SF','.DSA','.EC')) or i.filename=='META-INF/MANIFEST.MF'):continue
  item=copy.copy(i);item.extra=b''
  with b.open(item,'w') as dest:
   if i.filename=='AndroidManifest.xml':dest.write(repair(a.read(i)))
   else:
    with a.open(i) as src:shutil.copyfileobj(src,dest,1024*1024)
 assert 'classes14.dex' not in a.namelist()
 b.write(r/'dex/classes.dex','classes14.dex',compress_type=ZIP_DEFLATED)

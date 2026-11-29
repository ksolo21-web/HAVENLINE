"""Preserve the Meshy master's positions, UVs, materials, and explicit corner normals on remaining vertices."""
import ctypes as c
import json,struct,sys
from pathlib import Path
import numpy as np

master, output, lib = (Path(x) for x in sys.argv[1:4])
b=master.read_bytes()
magic,version,size,jlen,jtag=struct.unpack_from('<IIIII',b)
assert (magic,version,size,jtag)==(0x46546c67,2,len(b),0x4e4f534a)
j=json.loads(b[20:20+jlen])
assert len(j['meshes'])==1 and len(j['meshes'][0]['primitives'])==1
prim=j['meshes'][0]['primitives'][0]
data=b[28+jlen:]
def arr(key, dtype, width):
 a=j['accessors'][prim['attributes'][key] if key!='INDEX' else prim['indices']]
 v=j['bufferViews'][a['bufferView']]
 assert not v.get('byteStride')
 x=np.frombuffer(data,offset=v.get('byteOffset',0)+a.get('byteOffset',0),count=a['count']*width,dtype=dtype)
 return x.reshape(-1,width) if width>1 else x
pos=arr('POSITION','<f4',3); norm=arr('NORMAL','<f4',3); uv=arr('TEXCOORD_0','<f4',2); idx=arr('INDEX','<u4',1)
weights=np.array([.60,.60,.60,1.8,1.8],dtype='<f4')
attrs=np.ascontiguousarray(np.column_stack((norm,uv)),dtype='<f4')
opts=int(sys.argv[5]) if len(sys.argv)>5 else 0
target=int(sys.argv[4])
res=c.CDLL(str(lib.resolve())).meshopt_simplifyWithAttributes
res.restype=c.c_size_t
res.argtypes=[c.c_void_p,c.c_void_p,c.c_size_t,c.c_void_p,c.c_size_t,c.c_size_t,c.c_void_p,c.c_size_t,c.c_void_p,c.c_size_t,c.c_void_p,c.c_size_t,c.c_float,c.c_uint,c.POINTER(c.c_float)]
dest=np.empty_like(idx); error=c.c_float()
n=res(dest.ctypes.data,idx.ctypes.data,len(idx),pos.ctypes.data,len(pos),12,attrs.ctypes.data,20,weights.ctypes.data,5,None,target*3,.040,opts,c.byref(error))
assert 0<n<len(idx) and n%3==0
used,remap=np.unique(dest[:n],return_inverse=True)
assert len(used)<=len(pos)
buf=bytearray()
# The source packs each accessor or image into its own non-interleaved buffer view.
for i,v in enumerate(j['bufferViews']):
 start=v.get('byteOffset',0); length=v['byteLength']
 matched=[a for a in j['accessors'] if a['bufferView']==i]
 assert len(matched)<=1
 if matched:
  a=matched[0]
  assert a.get('byteOffset',0)==0 and a['componentType'] in (5125,5126)
  if a is j['accessors'][prim['indices']]:
   payload=remap.astype('<u4').tobytes(); a['count']=n
  else:
   w=int(a['type'][-1]); unit=np.frombuffer(data[start:start+length],dtype='<f4').reshape(-1,w)[used]
   payload=unit.tobytes(); a['count']=len(used)
   if 'min' in a: a['min']=unit.min(axis=0).tolist();a['max']=unit.max(axis=0).tolist()
 else:
  payload=data[start:start+length]
 v['byteOffset']=len(buf);v['byteLength']=len(payload)
 buf.extend(payload);buf.extend(b'\0'*(-len(buf)%4))
j['buffers'][0]['byteLength']=len(buf)
raw=json.dumps(j,separators=(',',':')).encode();raw+=b' '*(-len(raw)%4)
output.write_bytes(struct.pack('<IIIII',magic,version,28+len(raw)+len(buf),len(raw),jtag)+raw+struct.pack('<II',len(buf),0x004e4942)+buf)
print(json.dumps(dict(triangles=n//3,vertices=len(used),geometry_attribute_error=error.value,options=opts,requested_triangles=target)))

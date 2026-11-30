import argparse, ctypes, io, json, math, os, pathlib, struct
import numpy as np
from scipy.spatial.transform import Rotation
from PIL import Image, ImageDraw, ImageFont

HERE=pathlib.Path(__file__).parent
def check_supported(g):
 errors=[]
 if g.get('extensionsRequired'):errors.append('required extensions')
 if len(g.get('meshes',[]))!=1 or sum('mesh' in n for n in g.get('nodes',[]))!=1:errors.append('multiple or missing meshes/instances')
 if len(g.get('skins',[]))>1:errors.append('multiple skins')
 if any('inverseBindMatrices' not in s for s in g.get('skins',[])):errors.append('implicit inverse bind matrices')
 if any(a.get('sparse') or 'bufferView' not in a for a in g.get('accessors',[])):errors.append('sparse/non-buffer accessors')
 for mesh in g.get('meshes',[]):
  if len(mesh.get('primitives',[]))!=1:errors.append('multiple primitives')
  for p in mesh.get('primitives',[]):
   if p.get('mode',4)!=4 or 'indices' not in p:errors.append('non-indexed triangle primitive')
   if p.get('targets') or p.get('extensions'):errors.append('morph/compressed primitive')
   if not {'POSITION','NORMAL','TEXCOORD_0'}<=set(p.get('attributes',{})):errors.append('missing position/normal/UV')
   if 'JOINTS_1' in p.get('attributes',{}):errors.append('more than four skin influences')
 for a in g.get('animations',[]):
  if any(s.get('interpolation','LINEAR') not in ['LINEAR','STEP'] for s in a['samplers']):errors.append('cubic animation')
  if any(c['target']['path'] not in ['translation','rotation','scale'] for c in a['channels']):errors.append('morph animation')
 if any('bufferView' not in im for im in g.get('images',[])):errors.append('external images')
 if any(b.get('uri') for b in g.get('buffers',[])):errors.append('external buffers')
 if any(v.get('extensions') for v in g.get('bufferViews',[])):errors.append('compressed buffer views')
 for mat in g.get('materials',[]):
  if 'baseColorTexture' not in mat.get('pbrMetallicRoughness',{}):errors.append('missing base-color texture')
  pbr=mat.get('pbrMetallicRoughness',{})
  if pbr.get('baseColorFactor',[1,1,1,1])!=[1,1,1,1] or pbr.get('baseColorTexture',{}).get('texCoord',0)!=0:errors.append('non-default base-color factor/UV set')
  if mat.get('alphaMode','OPAQUE')!='OPAQUE' or mat.get('extensions'):errors.append('transparent/extended material')
 if errors:raise ValueError('Unsupported by GLB fallback: '+', '.join(sorted(set(errors)))+'. Use a compatible DCC/engine renderer.')
def save_image(im,path):
 path=pathlib.Path(path);path.parent.mkdir(parents=True,exist_ok=True)
 encoded=io.BytesIO();im.save(encoded,format='JPEG' if path.suffix.lower() in ['.jpg','.jpeg'] else 'PNG');data=encoded.getvalue()
 temp=path.with_name(path.name+f'.{os.getpid()}.tmp')
 with temp.open('wb') as f:f.write(data);f.flush();os.fsync(f.fileno())
 temp.replace(path)
class GLB:
 def __init__(self,path):
  self.path=pathlib.Path(path);b=self.path.read_bytes()
  if len(b)<28 or struct.unpack_from('<III',b)!=(0x46546c67,2,len(b)):raise ValueError('Not a valid GLB 2.0 container')
  jl=struct.unpack_from('<I',b,12)[0];self.j=json.loads(b[20:20+jl]);check_supported(self.j);self.bin=b[28+jl:];self.cache={}
  self.meshnode=next(i for i,n in enumerate(self.j['nodes']) if 'mesh' in n)
  self.primitive=self.j['meshes'][self.j['nodes'][self.meshnode]['mesh']]['primitives'][0]
  attrs=self.primitive['attributes'];self.pos=self.acc(attrs['POSITION']);self.norm=self.acc(attrs['NORMAL']);self.uv=self.acc(attrs['TEXCOORD_0']);self.faces=self.acc(self.primitive['indices']).reshape(-1,3)
  self.skin=self.j.get('skins',[None])[0]
  if self.skin:
   self.joints=self.acc(attrs['JOINTS_0']).astype(int);self.weights=self.acc(attrs['WEIGHTS_0']);self.ibm=self.acc(self.skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
  material=self.j['materials'][self.primitive.get('material',0)];texture=material['pbrMetallicRoughness']['baseColorTexture']['index'];im=self.j['images'][self.j['textures'][texture]['source']];bv=self.j['bufferViews'][im['bufferView']];start=bv.get('byteOffset',0);self.tex=np.array(Image.open(io.BytesIO(self.bin[start:start+bv['byteLength']])).convert('RGB'))
 def acc(self,index):
  if index in self.cache:return self.cache[index]
  a=self.j['accessors'][index];v=self.j['bufferViews'][a['bufferView']];dtype={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];start=v.get('byteOffset',0)+a.get('byteOffset',0);dt=np.dtype(dtype);stride=v.get('byteStride',dt.itemsize*n);out=np.ndarray((a['count'],n),dtype=dt,buffer=self.bin,offset=start,strides=(stride,dt.itemsize)).copy()
  if a.get('normalized') and np.issubdtype(dt,np.integer):out=np.maximum(out.astype(float)/np.iinfo(dt).max,-1)
  self.cache[index]=out;return out
 def duration(self,animation):
  return max(float(self.acc(s['input'])[-1,0]) for s in self.j['animations'][animation]['samplers'])
 def globals(self,animation=None,time=0):
  nodes=self.j['nodes'];trs=[{'translation':np.array(n.get('translation',[0,0,0]),float),'rotation':np.array(n.get('rotation',[0,0,0,1]),float),'scale':np.array(n.get('scale',[1,1,1]),float)} for n in nodes]
  if animation is not None:
   anim=self.j['animations'][animation]
   for ch in anim['channels']:
    s=anim['samplers'][ch['sampler']];times=self.acc(s['input'])[:,0];values=self.acc(s['output']);target=ch['target']
    if len(times)==1:trs[target['node']][target['path']]=values[0];continue
    t=float(np.clip(time,times[0],times[-1]));k=min(max(0,int(np.searchsorted(times,t,side='right')-1)),len(times)-2);f=(t-times[k])/(times[k+1]-times[k]);a=values[k].astype(float);b=values[k+1].astype(float)
    if s.get('interpolation','LINEAR')=='STEP':value=a
    elif target['path']=='rotation':
     dot=float(a@b)
     if dot<0:b=-b;dot=-dot
     if dot>0.9995:value=a*(1-f)+b*f;value/=np.linalg.norm(value)
     else:
      angle=math.acos(np.clip(dot,-1,1));value=(math.sin((1-f)*angle)*a+math.sin(f*angle)*b)/math.sin(angle)
    else:value=a*(1-f)+b*f
    trs[target['node']][target['path']]=value
  local=[]
  for n,tr in zip(nodes,trs):
   m=np.eye(4)
   if 'matrix'in n:m=np.array(n['matrix']).reshape(4,4).T
   else:m[:3,:3]=Rotation.from_quat(tr['rotation']).as_matrix()@np.diag(tr['scale']);m[:3,3]=tr['translation']
   local.append(m)
  glob=[None]*len(nodes);parents={c:i for i,n in enumerate(nodes) for c in n.get('children',[])}
  def calc(i):
   if glob[i] is None:glob[i]=calc(parents[i])@local[i] if i in parents else local[i]
   return glob[i]
  for i in range(len(nodes)):calc(i)
  return np.array(glob)
 def pose(self,animation=None,time=0):
  g=self.globals(animation,time)
  if not self.skin:
   return self.pos@g[self.meshnode,:3,:3].T+g[self.meshnode,:3,3],self.norm@g[self.meshnode,:3,:3].T
  mats=g[self.skin['joints']]@self.ibm
  blended=np.einsum('vk,vkij->vij',self.weights,mats[self.joints])
  p=np.einsum('vij,vj->vi',blended[:,:3,:3],self.pos)+blended[:,:3,3]
  linear=blended[:,:3,:3]
  gram=np.einsum('nji,njk->nik',mats[:,:3,:3],mats[:,:3,:3])
  isotropic=np.trace(gram,axis1=1,axis2=2)[:,None,None]/3*np.eye(3)
  if np.max(np.abs(gram-isotropic))>1e-5:
   linear=np.linalg.inv(linear).transpose(0,2,1)
  n=np.einsum('vij,vj->vi',linear,self.norm);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15)
  return p,n

lib=None
def raster_library():
 global lib
 if lib is None:
  name=os.environ.get('RIG_CRITIC_RASTER_LIBRARY')
  if not name:raise RuntimeError('Set RIG_CRITIC_RASTER_LIBRARY to the raster.so compiled in the task directory; see references/renderer.md')
  lib=ctypes.CDLL(name)
 return lib
def ptr(a):return a.ctypes.data_as(ctypes.c_void_p)
def render(model,path,angle=0,elevation=6,animation=None,time=0,size=(900,1000),caption=None,center=None,span=None):
 p,n=model.pose(animation,time);W,H=size
 if center is None:
  rest=model.pose()[0];center=(rest.max(0)+rest.min(0))/2
  # Camera tracks horizontal travel so every phase is fully inspectable.
  center[[0,2]]=(p.max(0)+p.min(0))[[0,2]]/2
 if span is None:
  rest=model.pose()[0];span=(rest[:,1].max()-rest[:,1].min())*1.2
 az=math.radians(angle);el=math.radians(elevation);direction=np.array([math.sin(az)*math.cos(el),math.sin(el),math.cos(az)*math.cos(el)]);right=np.cross([0,1,0],direction);right/=np.linalg.norm(right);up=np.cross(direction,right);scale=(H-65)/span
 projected=np.column_stack(((p-center)@right*scale+W/2,-(p-center)@up*scale+H/2,-(p-center)@direction))
 P=np.ascontiguousarray(projected,dtype=np.float32);N=np.ascontiguousarray(n,dtype=np.float32);UV=np.ascontiguousarray(model.uv,dtype=np.float32);F=np.ascontiguousarray(model.faces,dtype=np.uint32);T=np.ascontiguousarray(model.tex,dtype=np.uint8);out=np.empty((H,W,3),dtype=np.uint8)
 raster_library().raster(W,H,len(P),ptr(P),ptr(N),ptr(UV),len(F),ptr(F),T.shape[1],T.shape[0],ptr(T),ptr(out))
 im=Image.fromarray(out);draw=ImageDraw.Draw(im)
 try:font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20)
 except:font=None
 draw.rectangle((0,0,W,48),fill='#121a25');draw.text((17,12),caption or f'{model.path.stem} | {angle}°',font=font,fill='#eef3fa')
 path=pathlib.Path(path);save_image(im,path);return im

def sheet(files,path,columns=3,thumb=(420,467)):
 rows=math.ceil(len(files)/columns);im=Image.new('RGB',(columns*thumb[0],rows*thumb[1]),'#17212c')
 for k,f in enumerate(files):
  p=Image.open(f);p.thumbnail(thumb,Image.Resampling.LANCZOS);im.paste(p,((k%columns)*thumb[0],(k//columns)*thumb[1]))
 save_image(im,path)

if __name__=='__main__':
 ap=argparse.ArgumentParser();ap.add_argument('input');ap.add_argument('output');ap.add_argument('--label',default='Baseline');args=ap.parse_args();model=GLB(args.input);out=pathlib.Path(args.output);out.mkdir(parents=True,exist_ok=True);files=[]
 for title,angle in [('Front',0),('Back',180),('Left',-90),('Right',90),('Front quarter',35),('Rear quarter',145)]:
  f=out/f'rest_{angle}.png';render(model,f,angle=angle,caption=f'{args.label} · rest · {title}');files.append(f)
 sheet(files,out/'rest_multiview.jpg')
 for ai,a in enumerate(model.j.get('animations',[])):
  end=model.duration(ai);start=min(float(model.acc(s['input'])[0,0]) for s in a['samplers']);duration=end-start;name=a.get('name',str(ai)).split(':')[-1];files=[]
  for phase in [0,.125,.25,.375,.5,.625,.75,.875]:
   for title,angle in [('Front quarter',35),('Side',90)]:
    f=out/f'{name}_{phase:.3f}_{angle}.png';render(model,f,angle=angle,animation=ai,time=start+phase*duration,caption=f'{args.label} · {name} · {phase:.0%} · {title}');files.append(f)
  sheet(files,out/f'{name}_phases.jpg',columns=4,thumb=(400,444))
 print(json.dumps({'path':args.input,'animations':[(a.get('name'),model.duration(i)) for i,a in enumerate(model.j.get('animations',[]))],'bounds':[model.pose()[0].min(0).tolist(),model.pose()[0].max(0).tolist()],'out':str(out)}))

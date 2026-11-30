import sys,math,pathlib,json,hashlib,ctypes,subprocess
import numpy as np
from PIL import Image,ImageDraw,ImageFont
SKILL='/home/agent/.codex/skills/remote-skills/skill-6a9d730d8f088191adfd4c13f733409d/scripts'
sys.path.insert(0,SKILL)
from render_glb import GLB,ptr
HERE=pathlib.Path(__file__).parent
lib=ctypes.CDLL(str(HERE/'raster_ground.so'))
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',15)
views=[('front',0),('back',180),('left',-90),('right',90),('front_quarter',35),('rear_quarter',145)]
def render(m,p,n,angle,center,span,size=(540,640),label='',legs=False,elevation=0.0):
 W,H=size;el=math.radians(elevation);az=math.radians(angle)
 direction=np.array([math.sin(az)*math.cos(el),math.sin(el),math.cos(az)*math.cos(el)])
 right=np.cross([0,1,0],direction);right/=np.linalg.norm(right);up=np.cross(direction,right)
 scale=(H-55)/span
 yy,xx=np.meshgrid(np.arange(H),np.arange(W),indexing='ij')
 shade=np.clip(36+5*(yy/H),0,255).astype(np.uint8)
 out=np.stack([shade,shade+7,shade+15],axis=2)
 horizon=H/2+center[1]*scale
 out[yy>=horizon]=[52,65,78]
 out[np.abs(yy-horizon)<1.5]=[160,180,200]
 # Physical y=0 is projected from the known model ground, with no per-frame adjustment.
 projected=np.column_stack(((p-center)@right*scale+W/2,-(p-center)@up*scale+H/2,-(p-center)@direction))
 P=np.ascontiguousarray(projected,dtype=np.float32);N=np.ascontiguousarray(n,dtype=np.float32)
 UV=np.ascontiguousarray(m.uv,dtype=np.float32);F=np.ascontiguousarray(m.faces,dtype=np.uint32);T=np.ascontiguousarray(m.tex,dtype=np.uint8)
 out=np.ascontiguousarray(out,dtype=np.uint8)
 lib.raster(W,H,len(P),ptr(P),ptr(N),ptr(UV),len(F),ptr(F),T.shape[1],T.shape[0],ptr(T),ptr(out))
 im=Image.fromarray(out);d=ImageDraw.Draw(im);d.rectangle((0,0,W,32),fill='#121a25');d.text((8,8),label,font=font,fill='white')
 return im
def sheet(paths,out,columns=6,thumb=(270,320)):
 im=Image.new('RGB',(columns*thumb[0],math.ceil(len(paths)/columns)*thumb[1]),'#17212c')
 for k,p in enumerate(paths):
  x=Image.open(p).convert('RGB');x.thumbnail(thumb);im.paste(x,((k%columns)*thumb[0],(k//columns)*thumb[1]))
 im.save(out)
if __name__=='__main__':
 src=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
 m=GLB(src);rest=m.pose()[0];lo=rest.min(0);hi=rest.max(0);height=hi[1]-lo[1]
 manifest={'candidate':str(src.resolve()),'sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'renderer':'real textured triangle CPU raster; no PBR certification','fps':30,'clips':[],'rest_bounds':[lo.tolist(),hi.tolist()]}
 for ai,a in enumerate(m.j.get('animations',[])):
  if len(sys.argv)>3 and a.get('name') not in sys.argv[3:]:continue
  dur=m.duration(ai);start=min(float(m.acc(s['input'])[0,0]) for s in a['samplers']);duration=dur-start
  name=a.get('name',str(ai)).replace(':','_').replace('/','_');clip=out/name;clip.mkdir(exist_ok=True)
  nf=max(12,math.ceil(duration*30));times=np.linspace(start,dur,nf,endpoint=False)
  frames_by_view={v:[] for v,_ in views};legs_by_view={v:[] for v,_ in views[:4]}
  for fi,t in enumerate(times):
   p,n=m.pose(ai,float(t));center=(lo+hi)/2
   center[[0,2]]=(p.min(0)+p.max(0))[[0,2]]/2
   legs_center=center.copy();legs_center[1]=lo[1]+height*.29
   lower=p[rest[:,1]<lo[1]+height*.48]
   legs_center[[0,2]]=(lower.min(0)+lower.max(0))[[0,2]]/2
   for title,angle in views:
    d=clip/title;d.mkdir(exist_ok=True);f=d/f'{fi:04d}.png'
    valid=False
    if f.exists():
     try:
      with Image.open(f) as existing:existing.verify()
      valid=True
     except Exception:pass
    if not valid:
     im=render(m,p,n,angle,center,height*1.18,label=f'{name} | {title} | {t:.3f}s');im.save(f)
    frames_by_view[title].append(f)
   for title,angle in views[:4]:
    d=clip/('legs_'+title);d.mkdir(exist_ok=True);f=d/f'{fi:04d}.png'
    valid=False
    if f.exists():
     try:
      with Image.open(f) as existing:existing.verify()
      valid=True
     except Exception:pass
    if not valid:
     im=render(m,p,n,angle,legs_center,height*.74,size=(640,640),label=f'{name} legs | {title} | {t:.3f}s',legs=True);im.save(f)
    legs_by_view[title].append(f)
  videos=[];sheets=[]
  for title,paths in list(frames_by_view.items())+[(f'legs_{v}',p) for v,p in legs_by_view.items()]:
   s=clip/(title+'_all_frames.jpg');sheet(paths,s);sheets.append(str(s))
   vp=clip/(title+'.mp4')
   cmd=['ffmpeg','-y','-loglevel','error','-framerate',str(nf/duration),'-i',str(clip/title/'%04d.png'),'-vf','pad=ceil(iw/2)*2:ceil(ih/2)*2','-c:v','libx264','-crf','20','-pix_fmt','yuv420p',str(vp)]
   subprocess.run(cmd,check=True);videos.append(str(vp))
  manifest['clips'].append({'name':a.get('name'),'duration':duration,'frames':nf,'start':start,'end':dur,'sheets':sheets,'videos':videos})
 (out/'manifest.json').write_text(json.dumps(manifest,indent=2))
 print(json.dumps({'status':'captured','manifest':str(out/'manifest.json')}))

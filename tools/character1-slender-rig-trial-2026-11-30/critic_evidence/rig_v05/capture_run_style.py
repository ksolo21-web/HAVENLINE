from pathlib import Path
import sys,math,json,hashlib,ctypes,subprocess,os,time
import numpy as np
from PIL import Image,ImageDraw,ImageFont
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB,ptr
SRC=ROOT/'local_rig/character1-slender-rig-v05.glb';EXPECTED='52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
assert hashlib.sha256(SRC.read_bytes()).hexdigest()==EXPECTED
m=GLB(SRC);rest,_=m.pose();floor=-0.9519140124320984;lo=rest.min(0);hi=rest.max(0);height=hi[1]-lo[1];base_center=(lo+hi)*.5
lib=ctypes.CDLL(str(HERE/'raster_ground.so'));font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',14)
F=np.ascontiguousarray(m.faces,dtype=np.uint32);UV=np.ascontiguousarray(m.uv,dtype=np.float32);T=np.ascontiguousarray(m.tex,dtype=np.uint8)
views=[('front',0),('back',180),('left_side',90),('right_side',-90)]
rootnode=next(i for i,n in enumerate(m.j['nodes']) if n.get('name')=='Root')
rootrest=m.globals()[rootnode,:3,3]
def render(p,n,angle,center,span,size,label,grid=True):
 W,H=size;az=math.radians(angle);direction=np.array([math.sin(az),0,math.cos(az)]);right=np.array([math.cos(az),0,-math.sin(az)]);up=np.array([0,1,0]);scale=(H-55)/span
 out=np.empty((H,W,3),dtype=np.uint8);out[:]=[32,41,54];line=H/2+(center[1]-floor)*scale
 if line<H:out[max(0,int(math.ceil(line))):]=[50,63,77]
 im=Image.fromarray(out);d=ImageDraw.Draw(im);d.line((0,line,W,line),fill=(175,190,207),width=2)
 if grid:
  for z in np.arange(-3.0,4.001,.1):
   for x in [-.5,0,.5]:
    gp=np.array([x,floor,z]);xp=float((gp-center)@right*scale+W/2)
    if -2<=xp<W+2:d.line((xp,line,xp,line+6),fill=(113,133,155),width=1)
 out=np.ascontiguousarray(im,dtype=np.uint8)
 projected=np.column_stack(((p-center)@right*scale+W/2,-(p-center)@up*scale+H/2,-(p-center)@direction));P=np.ascontiguousarray(projected,dtype=np.float32);N=np.ascontiguousarray(n,dtype=np.float32)
 lib.raster(W,H,len(P),ptr(P),ptr(N),ptr(UV),len(F),ptr(F),T.shape[1],T.shape[0],ptr(T),ptr(out))
 im=Image.fromarray(out);d=ImageDraw.Draw(im);d.rectangle((0,0,W,30),fill='#111925');d.text((8,7),label,font=font,fill='white');return im

def sheet(paths,out,columns=6,thumb=(240,280)):
 sh=Image.new('RGB',(columns*thumb[0],math.ceil(len(paths)/columns)*thumb[1]),'#17212c')
 for k,path in enumerate(paths):
  im=Image.open(path).convert('RGB');im.thumbnail(thumb);sh.paste(im,((k%columns)*thumb[0],(k//columns)*thumb[1]))
 sh.save(out,quality=90)
manifest={'candidate':str(SRC),'sha256':EXPECTED,'scope':'Frozen v05 targeted run-style capture; actual full cycles, not release or hand-function approval','renderer':'Actual exported GLB skinning and textured-triangle CPU raster; no PBR certification','ground_y':floor,'vertical_camera_and_floor':'Fixed for all times; no per-frame height correction','forward_cameras':'Whole body cameras fixed at midpoint of declared +Z travel; lower-body cameras track Root X/Z only. Ground ticks remain at fixed world X/Z.','clips':[]}
for ai,a in enumerate(m.j['animations']):
 if a['name'] not in ['Run','RunForward']:continue
 name=a['name'];duration=m.duration(ai);forward=name.endswith('Forward');base=name.replace('Forward','');clip=HERE/'run_style/cycles'/name;clip.mkdir(parents=True,exist_ok=True);nf=round(duration*60);times=np.linspace(0,duration,nf,endpoint=False);clip_views=views[2:] if forward else views;leg_views=[] if forward else views[2:];paths={v:[] for v,_ in clip_views};paths.update({f'legs_{v}':[] for v,_ in leg_views})
 travel=m.globals(ai,duration)[rootnode,:3,3]-m.globals(ai,0)[rootnode,:3,3]
 for fi,t in enumerate(times):
  p,n=m.pose(ai,float(t));root_delta=m.globals(ai,float(t))[rootnode,:3,3]-rootrest
  center=base_center.copy();center[[0,2]]+=travel[[0,2]]*.5
  for v,angle in clip_views:
   folder=clip/v;folder.mkdir(exist_ok=True);fn=folder/f'{fi:04d}.png';size=(900,760) if forward else (600,700)
   if not fn.exists():render(p,n,angle,center,height*1.18,size,f'{name} {v} | {t:.4f}s | {fi+1}/{nf}').save(fn)
   paths[v].append(fn)
  center=base_center.copy();center[1]=floor+height*.255;center[[0,2]]+=root_delta[[0,2]]
  for v,angle in leg_views:
   folder=clip/('legs_'+v);folder.mkdir(exist_ok=True);fn=folder/f'{fi:04d}.png'
   if not fn.exists():render(p,n,angle,center,height*.64,(720,700),f'{name} lower {v} | {t:.4f}s | {fi+1}/{nf}').save(fn)
   paths['legs_'+v].append(fn)
  if fi%10==0:print(json.dumps({'clip':name,'frame':fi+1,'total':nf}),flush=True)
 videos=[];sheets=[]
 for v,files in paths.items():
  out=clip/(v+'_all_frames.jpg');sheet(files,out);sheets.append(str(out));vid=clip/(v+'.mp4');subprocess.run(['ffmpeg','-y','-loglevel','error','-framerate',str(nf/duration),'-i',str(clip/v/'%04d.png'),'-c:v','libx264','-threads','1','-crf','19','-pix_fmt','yuv420p',str(vid)],check=True);videos.append(str(vid))
 manifest['clips'].append({'name':name,'duration':duration,'frames_per_view':nf,'actual_frames_per_second':nf/duration,'times':times.tolist(),'root_displacement':travel.tolist(),'views':list(paths),'sheets':sheets,'videos':videos})
 (HERE/'run-style-manifest.partial.json').write_text(json.dumps(manifest,indent=2)+'\n')
 print(json.dumps({'complete_clip':name,'views':len(paths),'frames':nf*len(paths)}),flush=True)
manifest['candidate_hash_unchanged']=hashlib.sha256(SRC.read_bytes()).hexdigest()==EXPECTED
(HERE/'run-style-manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
print('ALL CYCLE CAPTURES COMPLETE',flush=True)

from pathlib import Path
import sys,math,ctypes,json,hashlib
import numpy as np
from PIL import Image,ImageDraw,ImageFont
H=Path(__file__).resolve().parent;R=H.parents[1];sys.path.insert(0,str(R/'pipeline_tools/deps'));from render_glb import GLB,ptr
m=GLB(R/'local_rig/character1-slender-rig-v03.glb');ids={a['name']:i for i,a in enumerate(m.j['animations'])};lib=ctypes.CDLL(str(H/'raster_ground.so'));F=np.ascontiguousarray(m.faces,np.uint32);UV=np.ascontiguousarray(m.uv,np.float32);T=np.ascontiguousarray(m.tex,np.uint8);font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',15)
out=H/'collision_quick/context_renders';out.mkdir(exist_ok=True);man=[]
cases=[('Run_left_armpit','Run',.2,32914,43217,.24,[0,65,130]),('Walk_right_armpit','Walk',.3,58888,73787,.24,[0,-65,-130]),('Run_coat_thigh','Run',.2,70603,100815,.29,[0,-55,55]),('Run_left_knee_back','Run',.2,126240,126600,.23,[145,180,90])]
for name,clip,t,fa,fb,span,angles in cases:
 p,n=m.pose(ids[clip],t);center=p[m.faces[[fa,fb]]].mean((0,1));files=[]
 for az in angles:
  W,Hh=700,720;rad=math.radians(az);el=math.radians(-12 if 'armpit' in name else 0);view=np.array([math.sin(rad)*math.cos(el),math.sin(el),math.cos(rad)*math.cos(el)]);right=np.cross([0,1,0],view);right/=np.linalg.norm(right);up=np.cross(view,right);scale=(Hh-65)/span;projected=np.column_stack(((p-center)@right*scale+W/2,-(p-center)@up*scale+Hh/2,-(p-center)@view));P=np.ascontiguousarray(projected,np.float32);N=np.ascontiguousarray(n,np.float32);a=np.empty((Hh,W,3),np.uint8);a[:]=[32,41,54];lib.raster(W,Hh,len(P),ptr(P),ptr(N),ptr(UV),len(F),ptr(F),T.shape[1],T.shape[0],ptr(T),ptr(a));im=Image.fromarray(a);d=ImageDraw.Draw(im);d.rectangle((0,0,W,36),fill='#111925');d.text((8,9),f'{name} {t:.3f}s | view {az} | actual full surface',font=font,fill='white');f=out/f'{name}_{az}.png';im.save(f)
  anno=im.copy();d=ImageDraw.Draw(anno)
  for fid,col in [(fa,'#ffca48'),(fb,'#53e0ff')]:
   xy=[tuple(projected[v,:2]) for v in m.faces[fid]];d.line(xy+[xy[0]],fill=col,width=3);cx,cy=np.mean(xy,axis=0);d.ellipse((cx-6,cy-6,cx+6,cy+6),outline=col,width=2)
  d.rectangle((0,Hh-34,W,Hh),fill='#111925');d.text((8,Hh-25),f'X-ray triangle outlines {fa} / {fb}; may be occluded',font=font,fill='white');af=out/f'{name}_{az}_xray.png';anno.save(af);files.extend([f,af])
 sh=Image.new('RGB',(1400,2160),'#17212c')
 for k,f in enumerate(files):sh.paste(Image.open(f),((k%2)*700,(k//2)*720))
 sf=out/f'{name}_context.jpg';sh.save(sf,quality=94);man.append({'case':name,'clip':clip,'time':t,'faces':[fa,fb],'center':center.tolist(),'span':span,'sheet':str(sf),'views':angles})
(out/'manifest.json').write_text(json.dumps({'candidate_sha256':'4d8ed29fd568c6689c33d8e18d5f6f3b7998fd2a5eb370a6102c482ba24d9c7a','full_mesh_rendered':True,'outline_panels_are_explicitly_xray_not_visibility_proof':True,'cases':man},indent=2)+'\n');print('Rendered 12 full-surface closeups plus labeled x-ray counterparts.')

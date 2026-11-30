import sys,pathlib,math,json,hashlib
import numpy as np
from PIL import ImageDraw
sys.path.insert(0,str(pathlib.Path(__file__).parent));from full_cycle import GLB,render,sheet
asset=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True);m=GLB(asset);names={n.get('name',str(i)):i for i,n in enumerate(m.j['nodes'])};manifest={'candidate':str(asset.resolve()),'sha256':hashlib.sha256(asset.read_bytes()).hexdigest(),'clips':[]}
for ai,a in enumerate(m.j['animations']):
 if len(sys.argv)>3 and a.get('name') not in sys.argv[3:]:continue
 name=a['name'];d=m.duration(ai);bones=[];low=[];loop=[]
 for ph in [0,.25,.5,.75]:
  t=d*ph;p,n=m.pose(ai,t);g=m.globals(ai,t)
  for az in [0,90]:
   c=np.array([0,.53,0]);span=1.3;im=render(m,p,n,az,c,span,size=(640,640),label=f'{name} {t:.6f}s textured bones az{az}');raw=out/f'{name}_leg_{ph}_{az}.png';im.save(raw);bones.append(raw)
   dr=ImageDraw.Draw(im);direction=np.array([math.sin(math.radians(az)),0,math.cos(math.radians(az))]);right=np.cross([0,1,0],direction);up=np.array([0,1,0]);scale=(640-55)/span
   def point(q):return (float((q-c)@right*scale+320),float(-(q-c)@up*scale+320))
   for side,color in [('L','#2bf5f2'),('R','#ff8c45')]:
    chain=['Pelvis','Thigh.'+side,'Shin.'+side,'Foot.'+side,'Toe.'+side]
    pts=[point(g[names[s],:3,3]) for s in chain]
    dr.line(pts,fill=color,width=3)
    for label,xy in zip(chain,pts):
     dr.ellipse((xy[0]-4,xy[1]-4,xy[0]+4,xy[1]+4),fill=color);dr.text((xy[0]+4,xy[1]-12),label,fill=color)
   f=out/f'{name}_bones_{ph}_{az}.png';im.save(f);bones.append(f)
  for az in [45,135]:
   f=out/f'{name}_under_{ph}_{az}.png';render(m,p,n,az,np.array([0,.57,0]),.82,size=(640,640),elevation=-20,label=f'{name} underside {t:.6f}s az{az}').save(f);low.append(f)
 for k,t in enumerate([d-1/30,d-1/120,d,0,1/120,1/30]):
  p,n=m.pose(ai,t)
  for az in [0,90]:
   f=out/f'{name}_loop_{k}_{az}.png';render(m,p,n,az,np.array([0,.72,0]),1.55,size=(640,640),label=f'{name} loop join {k} {t:.6f}s az{az}').save(f);loop.append(f)
 sheet(bones,out/f'{name}_bones_sheet.jpg',columns=4,thumb=(320,320));sheet(low,out/f'{name}_undersides.jpg',columns=4,thumb=(320,320));sheet(loop,out/f'{name}_loop.jpg',columns=6,thumb=(320,320))
 manifest['clips'].append({'name':name,'bone_sheet':str(out/f'{name}_bones_sheet.jpg'),'undersides':str(out/f'{name}_undersides.jpg'),'loop':str(out/f'{name}_loop.jpg')})
(out/'manifest.json').write_text(json.dumps(manifest,indent=2));print(out/'manifest.json')

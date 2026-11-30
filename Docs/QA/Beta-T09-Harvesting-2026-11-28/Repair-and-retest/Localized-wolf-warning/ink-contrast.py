from pathlib import Path
import json
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import binary_erosion

folder=Path(sys.argv[1]); rec=json.loads((folder/'Local-warning-readback.json').read_text())
y,x=np.mgrid[0:32,0:32];dx=np.abs(x-16)
for key,shot in rec['shots'].items():
    kind=shot['wolf']['mark']
    if kind==0: continue
    if kind==1:
        d=dx+np.abs(y-16)
        outline=d<=15
        light=(d<=10)&(d>=4)
    else:
        outline=(dx<=(y-1)*.52)&(y<=30)
        inside=(dx<=(y-7)*.52)&(y<=26)
        exclamation=(dx<=2)&(((y>=13)&(y<=20))|((y>=23)&(y<=25)))
        light=inside&~exclamation
    ink=binary_erosion(outline&~light)
    paper=binary_erosion(light)
    im=np.array(Image.open(folder/(key+'.png')).convert('RGB'))/255.
    x0,y0,x1,y1=shot['crop_xyxy']
    cut=im[y0:y1,x0:x1]
    linear=np.where(cut<=.04045,cut/12.92,((cut+.055)/1.055)**2.4)
    lum=linear@np.array([.2126,.7152,.0722])
    cx,cy=shot['wolf']['center_px'];radius=shot['wolf']['half_px']
    yy,xx=np.mgrid[y0:y1,x0:x1]
    u=np.clip(np.floor((xx+.5-cx)/radius*16+16).astype(int),0,31)
    v=np.clip(np.floor((yy+.5-cy)/radius*16+16).astype(int),0,31)
    dvals=lum[ink[v,u]];lvals=lum[paper[v,u]]
    dlo=float(np.median(dvals));lhi=float(np.median(lvals))
    shot['projected_ink_and_paper']={'dark_source_mask_pixels':int(dvals.size),'light_source_mask_pixels':int(lvals.size),'dark_median_luminance':dlo,'light_median_luminance':lhi,'contrast':float((lhi+.05)/(dlo+.05))}
    print(folder.name,key,round((lhi+.05)/(dlo+.05),2),dvals.size,lvals.size)
(folder/'Local-warning-readback.json').write_text(json.dumps(rec,indent=2)+'\n')

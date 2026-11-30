"""Actual foot-closeup renders and a material-point contact plot, read only."""
from pathlib import Path
from types import SimpleNamespace
import os
import sys
import json
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from PIL import ImageDraw, ImageFont
from verify_moderate_run import Evaluator, ROOT, OUT
from render_glb import render, sheet, save_image

os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
e=Evaluator();m=e.model;floor=-.9519140124320984
images=[]
for side,angle,track,times in [('L',90,95706,[.20416667,.24166667,.27083334,.33333334]),('R',-90,96939,[.61250001,.63333334,.66250001,.73333334])]:
    first=e.posed(e.world('RunForward',times[0]),np.array([track]))[0]
    center=np.array([first[0],floor+.20,first[2]-.04]);span=.48;W,H=680,680
    for t in times:
        world=e.world('RunForward',t);p=e.posed(world)
        matrices=world[e.jointnodes]@m.ibm.astype(float)
        normals=np.zeros_like(p)
        for k in range(4):
            normals+=e.weights[:,k,None]*np.einsum('nij,nj->ni',matrices[e.joints[:,k],:3,:3],m.norm.astype(float))
        normals/=np.linalg.norm(normals,axis=1)[:,None]
        proxy=SimpleNamespace(path=m.path,faces=m.faces,norm=normals,uv=m.uv,tex=m.tex,pose=lambda *a,pp=p,nn=normals,**kw:(pp,nn))
        path=OUT/f'foot-{side}-{t:.6f}.png'
        im=render(proxy,path,angle=angle,elevation=0,center=center,span=span,size=(W,H),caption=f'{side} RunForward {t:.5f}s | actual float32 keys')
        az=np.radians(angle);direction=np.array([np.sin(az),0,np.cos(az)]);right=np.cross([0,1,0],direction);up=np.array([0,1,0]);scale=(H-65)/span
        def project(point):return ((point-center)@right*scale+W/2,-(point-center)@up*scale+H/2)
        draw=ImageDraw.Draw(im);ground=project(np.array([0,floor,0]))[1]
        draw.line([(0,ground),(W,ground)],fill='#8a9bac',width=2)
        x,y=project(p[track]);x0,y0=project(first)
        draw.line([(x0,ground-35),(x0,ground+8)],fill='#f1ce70',width=2)
        draw.ellipse((x-5,y-5,x+5,y+5),fill='#ed5d54',outline='white',width=1)
        font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',17)
        drift=np.linalg.norm((p[track]-first)[[0,2]])*1000
        draw.rectangle((0,H-56,W,H),fill='#121a25')
        draw.text((12,H-50),f'Fixed material row {track}; horizontal drift {drift:.3f} mm',font=font,fill='white')
        draw.text((12,H-27),'Yellow: initial world position. Red: same material point.',font=font,fill='#dfd9ce')
        save_image(im,path);images.append(path)
sheet(images,OUT/'actual-forefoot-contact-eight-views.jpg',columns=4,thumb=(460,460))

data=np.load(OUT/'sampled-boot-positions.npz');times=data['times'];rows=data['rows'];positions=data['positions'];report=json.loads((OUT/'independent-kinematics-contact.json').read_text())
fig,axes=plt.subplots(2,2,figsize=(12,7),layout='constrained')
for col,side in enumerate(['L','R']):
    contact=report['contact'][side]
    groups=sorted(contact['persistent_low_band_segments'],key=lambda x:x['horizontal_displacement_from_first_m'],reverse=True)[:3]
    for record in groups:
        row=record['row'];j=int(np.flatnonzero(rows==row)[0]);pick=(times>=record['times_s'][0]-1e-10)&(times<=record['times_s'][1]+1e-10)
        p=positions[pick,j];z=(p[:,2]-p[0,2])*1000
        axes[0,col].plot(times[pick],z,label=f'row {row}')
        axes[1,col].plot(times[pick],(p[:,1]-floor)*1000,label=f'row {row}')
    axes[0,col].set_title(f'{side} — persistent lowest-band material tracks')
    axes[0,col].set_ylabel('World Z change from first sample (mm)');axes[0,col].legend()
    axes[1,col].set_ylabel('Height above fixed floor (mm)');axes[1,col].set_xlabel('RunForward time (s)')
    axes[1,col].axhline(0,color='#444444',linewidth=1);axes[1,col].axhline(.5,color='#777777',linestyle='--',label='authored .5 mm clearance')
    for ax in axes[:,col]:ax.grid(alpha=.2)
fig.suptitle('Trial 01: small backward forefoot slip during toe-off\nSame material rows while within 0.2 mm of the actual lowest sole; contact handoffs remain separate',fontsize=13)
fig.savefig(OUT/'actual-contact-material-tracks.png',dpi=160)
plt.close(fig)
(OUT/'contact-visual-manifest.json').write_text(json.dumps({'keys_sha256':'a7efbe3a3fa09a6d5411253ae57ae95a9bedfc7db197f5a74283ecb36a3cf920','preview_skin_sha256':'a136de05702c48414db3670f0602d8cc383acbb7cb43ca12383904de457721d6','views':[str(p.relative_to(ROOT)) for p in images],'camera':'Fixed per foot across all four times, exact source floor. Original complete mesh is rendered. No height correction, camera following, geometry clipping, or synthetic poses.','note':'The red point is a fixed material witness; it is not asserted to be the absolute minimum at every shown phase.'},indent=2)+'\n')
print(OUT/'actual-forefoot-contact-eight-views.jpg')

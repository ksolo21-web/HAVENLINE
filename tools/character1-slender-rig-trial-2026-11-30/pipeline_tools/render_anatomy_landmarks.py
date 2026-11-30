#!/usr/bin/env python3
"""Render the frozen mesh plus explicitly labeled X-ray fitting overlays."""
import hashlib
import json
import math
import os
from pathlib import Path
import sys
import numpy as np
from PIL import ImageDraw,ImageFont

ROOT=Path(__file__).resolve().parent.parent
SKILL=Path('/home/agent/.codex/skills/remote-skills/skill-6a9d730d8f088191adfd4c13f733409d/scripts')
sys.path.insert(0,str(SKILL))
import render_glb as renderer
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')


def project(points,center,angle,elevation,size,span):
    az=math.radians(angle);el=math.radians(elevation)
    direction=np.array([math.sin(az)*math.cos(el),math.sin(el),math.cos(az)*math.cos(el)])
    right=np.cross([0,1,0],direction);right/=np.linalg.norm(right)
    up=np.cross(direction,right);w,h=size;scale=(h-65)/span
    q=np.array(points)-center
    return np.column_stack((q@right*scale+w/2,-q@up*scale+h/2))


def render_hands(model,out):
    path=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
    if not path.exists():return []
    report=json.loads(path.read_text());files=[]
    colors={'thumb':'#ffbe45','index':'#59ecff','middle':'#82ff70','ring':'#fe8bdf','little':'#c5a1ff'}
    font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18)
    for side,sign in [('L',1),('R',-1)]:
        center=np.array([sign*.765,.44,-.015]);span=.29;size=(1300,1200)
        hand=report['hands'][side]
        for title,elevation in [('dorsal',85),('palmar',-85),('edge',0)]:
            f=out/f'hand_{side}_{title}.png'
            im=renderer.render(model,f,angle=0,elevation=elevation,size=size,center=center,span=span,caption=f'Source A {side} hand | fitted centers; white X = exact cleft | {title}')
            draw=ImageDraw.Draw(im)
            for digit,d in hand['digits'].items():
                labels=list(d['joints']);points=project([d['joints'][k]['position'] for k in labels],center,0,elevation,size,span)
                draw.line([tuple(p) for p in points],fill=colors[digit],width=5)
                for label,xy in zip(labels,points):
                    x,y=xy;draw.ellipse((x-6,y-6,x+6,y+6),fill=colors[digit],outline='#101826',width=2)
                    draw.text((x+6,y-24),digit[:2]+'.'+label,font=font,fill=colors[digit],stroke_width=2,stroke_fill='#101826')
            for web in report['digit_web_analysis']:
                if web['side']!=side:continue
                p=web['exact_distal_cleft_surface_witness']['position'];xy=project([p],center,0,elevation,size,span)[0];x,y=xy
                draw.line([(x-9,y-9),(x+9,y+9)],fill='white',width=3);draw.line([(x-9,y+9),(x+9,y-9)],fill='white',width=3)
            im.save(f);files.append(f)
    renderer.sheet(files,out/'hand_landmark_review.jpg',columns=3,thumb=(650,600))
    return files


def main():
    report=json.loads((ROOT/'evidence/anatomy_fit/body-landmarks.json').read_text())
    source=ROOT/'source'/(report['source_task_id']+'.glb')
    assert hashlib.sha256(source.read_bytes()).hexdigest()==report['source_sha256']
    model=renderer.GLB(source);p,_=model.pose();center=(p.min(0)+p.max(0))/2;span=2.2;size=(1300,1400)
    out=ROOT/'evidence/anatomy_fit/overlays';out.mkdir(parents=True,exist_ok=True)
    font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18)
    files=[]
    for name,angle in [('front',0),('side',90),('front_three_quarter',35),('rear_three_quarter',145)]:
        path=out/('body_'+name+'.png')
        im=renderer.render(model,path,angle=angle,elevation=0,size=size,center=center,span=span,caption='Source A | X-ray fitting estimates | '+name)
        draw=ImageDraw.Draw(im)
        chosen={k:v for k,v in report['landmarks'].items() if not (name=='side' and k.endswith('.R'))}
        names=list(chosen);points=project([chosen[k]['position'] for k in names],center,angle,0,size,span);pixel=dict(zip(names,points))
        for k,row in chosen.items():
            parent=row['parent']
            if parent in chosen and k not in ['Hips','Clavicle.L','Clavicle.R']:
                draw.line([tuple(pixel[parent]),tuple(pixel[k])],fill='#ffce46',width=4)
        for k,row in chosen.items():
            xy=pixel[k];x,y=xy;color='#42edf0' if row['role']=='fitted_joint' else '#ed76e8'
            draw.ellipse((x-5,y-5,x+5,y+5),fill=color,outline='#101826',width=1)
            if name!='side' or k in ['Hips','Spine','Chest','UpperChest','Neck','Head','LowerLeg.L','Foot.L','Toe.L']:
                draw.text((x+7,y-12),k,font=font,fill='#fff7ce',stroke_width=2,stroke_fill='#17212c')
        im.save(path);files.append(path)
    renderer.sheet(files,out/'body_landmark_review.jpg',columns=2,thumb=(650,700))
    hand_files=render_hands(model,out)
    print(json.dumps({'overlays':[str(p) for p in files],'sheet':str(out/'body_landmark_review.jpg'),'hand_overlays':[str(p) for p in hand_files]}))


if __name__=='__main__':main()

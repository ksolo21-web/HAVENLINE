"""pairsheet.py dir out.png tagA,tagB name1,name2,... [cell]  -> rows = names, cols = tags"""
import sys
from PIL import Image, ImageDraw, ImageFont
d,out,tags,names=sys.argv[1:5]; cell=int(sys.argv[5]) if len(sys.argv)>5 else 360
tags=tags.split(','); names=names.split(',')
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',15)
S=Image.new('RGB',(cell*len(tags),24+cell*len(names)),(30,30,34)); dr=ImageDraw.Draw(S)
for j,t in enumerate(tags): dr.text((j*cell+6,4),t.upper(),fill=(255,230,120) if j else (200,200,200),font=font)
for i,n in enumerate(names):
    for j,t in enumerate(tags):
        try:
            im=Image.open(f'{d}/{t}_{n}.png').convert('RGB'); im.thumbnail((cell,cell)); S.paste(im,(j*cell,24+i*cell))
        except FileNotFoundError: pass
    dr.text((4,24+i*cell+4),n,fill='white',font=font)
S.save(out); print(out,S.size)

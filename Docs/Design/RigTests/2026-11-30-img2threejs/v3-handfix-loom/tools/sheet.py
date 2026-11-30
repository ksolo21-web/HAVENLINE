"""Contact sheet: rows = poses, columns = (view x version). usage: sheet.py dir out.png side poses(csv) views(csv) tags(csv) [cell]"""
import sys
from PIL import Image, ImageDraw, ImageFont
d,out,side,poses,views,tags=sys.argv[1:7]; cell=int(sys.argv[7]) if len(sys.argv)>7 else 300
poses=poses.split(','); views=views.split(','); tags=tags.split(',')
try: font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',16)
except Exception: font=ImageFont.load_default()
cols=[(v,t) for v in views for t in tags]; H=28
S=Image.new('RGB',(90+cell*len(cols),H+cell*len(poses)),(30,30,34)); dr=ImageDraw.Draw(S)
for j,(v,t) in enumerate(cols): dr.text((90+j*cell+6,6),f'{t.upper()} {v}',fill=(255,230,120) if t=='after' else (200,200,200),font=font)
for i,p in enumerate(poses):
    dr.text((6,H+i*cell+cell//2-8),p,fill=(255,255,255),font=font)
    for j,(v,t) in enumerate(cols):
        try: im=Image.open(f'{d}/{t}_{p}_{side}_{v}.png').convert('RGB').resize((cell,cell),Image.LANCZOS); S.paste(im,(90+j*cell,H+i*cell))
        except FileNotFoundError: pass
S.save(out); print(out,S.size)

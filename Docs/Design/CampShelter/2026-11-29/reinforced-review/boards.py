from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import sys
p=Path(sys.argv[1])
FONT='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
BOLD='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def font(n,b=False):return ImageFont.truetype(BOLD if b else FONT,n)
def pic(pth,s):return Image.open(pth).convert('RGB').resize((s,s),Image.Resampling.LANCZOS)
navy=(16,24,38); fog=(174,197,217); white=(243,247,252); amber=(237,180,114)
c=Image.new('RGB',(1264,983),navy);d=ImageDraw.Draw(c)
d.text((25,16),'T11   /   SHELTER REINFORCEMENT',font=font(29,1),fill=white)
d.text((27,53),'Matched Blender camera, lighting and scale. No placement or release approval.',font=font(16),fill=fog)
for i, angle in enumerate([45,225]):
    for j, (key,label) in enumerate([('starter','STARTER BODY'),('view','REINFORCED CANDIDATE')]):
        x=25+612*i+303*j
        d.text((x,87),label,fill=amber if j else fog,font=font(14,1))
        q=p/f'{key}-{angle:03}.png'
        c.paste(pic(q,290),(x,111))
        d.text((x,419),'THREE-QUARTER   /   %s'%('FRONT' if i==0 else 'REAR'),fill=fog,font=font(13,1))
        c.paste(pic(q,158),(x+66,451))
d.text((25,623),'158 px equal-scale readability preview, not a gameplay screenshot.',font=font(16),fill=fog)
for i, (a,label) in enumerate([(90,'SIDE PROFILE'),(180,'REAR GABLE')]):
    x=25+317*i
    c.paste(pic(p/f'view-{a:03}.png',290),(x,679))
    d.text((x+12,944),label,font=font(14,1),fill=white)
d.text((660,705),'AUTHORING CHANGES',font=font(19,1),fill=amber)
for i,line in enumerate(['Full second masonry course with staggered joints','Shutter pairs and forged bands on both sides','Braced gables, reinforced corners and deeper eaves','Original lantern, ring door and timber body retained']):
    d.text((660,750+41*i),'• '+line,font=font(17),fill=white)
c.save(p/'T11-reinforced-shelter-comparison.jpg',quality=92,optimize=True)

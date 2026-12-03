from PIL import Image,ImageDraw
from pathlib import Path
import ast,json
out=[]
import sys
for z in (sys.argv[1:] or ['1','2']):
 f=Path(str(z))/'Static-device-coverage.json'
 if not f.exists():continue
 for case in json.loads(f.read_text())['rows']:
  v=case['presentation']['moving']
  if 'oremesh' not in v:continue
  px,py=case['declared_logical_size'];w,h=ast.literal_eval(v['logical_raster']);sx,sy=px/w,py/h
  pts=[(round(p[0]*sx),round(p[1]*sy)) for p in v['oremesh']['v']];faces=v['oremesh']['i']
  frame=Image.new('1',(px,py));draw=ImageDraw.Draw(frame)
  for n in range(0,len(faces),3):draw.polygon([pts[i] for i in faces[n:n+3]],fill=1)
  x,y,cw,ch=v['compass'];chip=(round(x*sx),round(y*sy),round((x+cw)*sx),round((y+ch)*sy));pixels=frame.histogram()[1];over=frame.crop(chip).histogram()[1]
  x,y,cw,ch=v['wolf_box'];wolf=(round(x*sx),round(y*sy),round((x+cw)*sx),round((y+ch)*sy))
  row=dict(zoom=z,case=case['id'],rar=case['declared_logical_size'],focus=v['focus'],kind=v['focus_kind'],quarry=v['ore_id'],stone_node=v['ore_name'],wolf=v['wolf_name'],rock_hits=v['ore_hits'],accepted=v['accepted'],cues=v['cue_trace'],quarry_bounds_px=frame.getbbox(),overlay_rect_px=chip,wolf_proxy_bounds_px=wolf,quarry_covered_pixels=over,quarry_silhouette_pixels=pixels,percent=round(100*over/pixels,3))
  print({k:v for k,v in row.items() if k not in ('accepted','cues')});print(row['accepted'],row['cues'][-3:]);out.append(row)
Path('Measurements-'+'-'.join(str(x) for x in (sys.argv[1:] or ['1','2']))+'.json').write_text(json.dumps(out,indent=2)+'\n')

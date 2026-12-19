"""Offline Aurora layout probe. Run with Python 3 and Pillow under Linux."""
import argparse
import hashlib
import json
import os
import subprocess
import tempfile
import time
from pathlib import Path
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[2] / 'HavenlineLevel1'
REF = HERE.parent / 'four_screen_layout'
SCREENS = json.loads((REF/'screens.json').read_text())
PANELS = json.loads((HERE/'panels.json').read_text())


def contrast(a,b):
    def luminance(rgb):
        units = [int(rgb[i:i+2],16)/255 for i in (0,2,4)]
        return sum(k*(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4)
                   for k,x in zip((.2126,.7152,.0722),units))
    lo,hi = sorted(map(luminance,(a,b)))
    return (hi+.05)/(lo+.05)


def overlaps(a,b):
    x,y,w,h=a
    u,v,s,t=b
    # Two controls must cover a common screen pixel. Compare pixel edges
    # after transforms, which can put adjacent rows 0.00004 px apart.
    return (round(x)<round(u+s) and round(u)<round(x+w) and
            round(y)<round(v+t) and round(v)<round(y+h))


def issues(page):
    spec=SCREENS[page['screen']]
    w,h=spec['size']
    unit=max(spec['ppi'],spec['density'])/160
    l,t,r,b=spec.get('insets',[0]*4)
    reserved=list(spec.get('cutouts',[]))
    if spec['panel']=='fold7_inner':
        mid=spec.get('hinge',[w/2,0,0])
        reserved.append([mid[0]+mid[2]/2-4*unit,0,8*unit,h] if w<h else [0,h/2-4*unit,w,8*unit])
    if spec['panel'].endswith('cover'):
        reserved.append([0,0,w,24*unit])
    buttons=[]
    reachable=False
    scrolls={v['control']:v['rect'] for v in page['controls'] if 'reach' in v}
    def visible(control):
        x,y,w,h=control['rect']
        for path,(a,b,c,d) in scrolls.items():
            if control['control'].startswith(path+'/'):
                end=min(x+w,a+c),min(y+h,b+d)
                x,y=max(x,a),max(y,b)
                w,h=end[0]-x,end[1]-y
        return [x,y,max(0,w),max(0,h)]

    for c in page['controls']:
        name=c['control']+' '+c.get('text','').replace('\n',' ')[:55]
        x,y,width,height=c['rect']
        vx,vy,vw,vh=visible(c)
        shown=vw>0 and vh>0
        if shown and (vx<l-.01 or vx+vw>w-r+.01 or vy<t-.01 or vy+vh>h-b+.01):
            yield 'error',name,'safe area',str(c['rect'])
        if shown and 'reach' not in c and any(overlaps(visible(c),zone) for zone in reserved):
            yield 'error',name,'reserved',str(c['rect'])
        if 'reach' in c and c['end']+.01<c['reach']:
            yield 'error',name,'scroll end',f"{c['end']} / {c['reach']}"
        if c.get('text'):
            if any(a>z+.01 for a,z in zip(c['need'],c['space'])):
                yield 'error',name,'text bounds',f"{c['need']} vs {c['space']}"
            ratio=contrast(c['fg'],c['bg'])
            c['ratio']=round(ratio,3)
            if ratio<(3 if c['px']/unit>=24 else 4.5):
                yield 'review',name,'style contrast',f'{ratio:.2f}'
        if c['interactive']:
            dp=min(width,height)*160/max(spec['ppi'],spec['density'])
            if dp<52:
                yield 'error' if dp<48 else 'warning',name,'target',f'{dp:.2f} dp'
            if not shown:
                continue
            if c['scroll'] and (round(vw)<round(width) or round(vh)<round(height)):
                yield 'review',name,'partly visible on open',f'{vw:.1f} × {vh:.1f} of {width:.1f} × {height:.1f} px'
            if c.get('text') in ('Close','×','Back','Retry','Continue','Continue offline'):
                reachable |= vx>=l and vy>=t and vx+vw<=w-r and vy+vh<=h-b
            for other in buttons:
                if overlaps(visible(c),visible(other)):
                    yield 'error',name,'overlap',f"{other['control']} {other.get('text','')[:32]} {visible(other)} vs {visible(c)}"
            buttons.append(c)
    if not reachable:
        yield 'error',page['panel'],'exit','No visible close, back or recovery action'


def sheets(folder,pages):
    target=folder/'sheets'
    target.mkdir(exist_ok=True)
    for name in sorted({p['panel'] for p in pages}):
        selected=[p for p in pages if p['panel']==name]
        cells=list(dict.fromkeys(p['screen'] for p in selected))
        sheet=Image.new('RGB',(240*min(4,len(cells)),540*((len(cells)+3)//4)),'#172637')
        draw=ImageDraw.Draw(sheet)
        for p in selected:
            idx=cells.index(p['screen'])
            x=idx%4*240
            y=idx//4*540+(270 if p['mode']=='Dark' else 0)
            with Image.open(folder/p['png']) as src:
                src.thumbnail((234,246))
                sheet.paste(src,(x+(240-src.width)//2,y+20))
            draw.text((x+4,y+2),p['screen']+' '+p['mode'],fill='white')
        sheet.save(target/(name+'.png'))


def report(folder,cells):
    pages=[]
    for key in cells:
        pages.extend(json.loads((folder/(key+'.json')).read_text()))
    lines=['# Panel audit','','|Severity|Panel|Screen|Mode|Control|Check|Measurement|','|---|---|---|---|---|---|---|']
    for p in pages:
        p['issues']=list(issues(p))
        for rank,control,rule,value in p['issues']:
            lines.append(f"|{rank}|[{p['panel']}]({p['png']})|{p['screen']}|{p['mode']}|{control.replace('|','/')}|{rule}|{value}|")
    counts={}
    for p in pages:
        for rank,_,rule,_ in p['issues']:
            key=(rank,rule)
            counts[key]=counts.get(key,0)+1
    lines[2:2]=[f"{len(pages)} captures",""]+[f"- {rank} · {rule} · {n}" for (rank,rule),n in sorted(counts.items())]+[""]
    (folder/'measurements.json').write_text(json.dumps(pages,sort_keys=True))
    (folder/'summary.md').write_text('\n'.join(lines)+'\n')
    sheets(folder,pages)
    print(len(pages),'captures,',sum(counts.values()),'findings')


def run(out,cells,full,panels):
    with tempfile.TemporaryDirectory(prefix='havenline-l1-v3-panels-') as tmp:
        home=Path(tmp)
        (home/'L1-DISPOSABLE').write_text('HAVENLINE-ALFRED-V3-DISPOSABLE\n')
        payload=(PROJECT/'tests/fixtures/w1_l10_start_v18.json').read_text()
        (home/'field-inventory-v1.json').write_text(json.dumps(dict(format=1,payload=payload,sha256=hashlib.sha256(payload.encode()).hexdigest())))
        project=home/'project'
        project.mkdir()
        for source in PROJECT.iterdir():
            (project/source.name).symlink_to(source)
        (project/'four_screen_probe').symlink_to(REF)
        (project/'audit_config.json').write_text(json.dumps(dict(output=str(out),cells=cells,full=full,panels=panels)))
        env=dict(PATH=os.environ['PATH'],HOME=tmp,LIBGL_ALWAYS_SOFTWARE='1',LP_NUM_THREADS='2')
        with (out/'engine.log').open('w') as log:
            code=subprocess.call(['xvfb-run','-a','--server-args','-screen 0 2800x2800x24',
                'godot','--path',str(project),'--rendering-method','gl_compatibility','--fixed-fps','60',
                '--windowed','--resolution','948x1048','--audio-driver','Dummy','-s',str(HERE/'probe.gd'),
                '--','--l1-disposable-profile='+tmp],env=env,stdout=log,stderr=subprocess.STDOUT)
        if code or any(s.startswith(('ERROR:','SCRIPT ERROR:')) for s in (out/'engine.log').read_text().splitlines()):
            raise SystemExit('Engine failed. See '+str(out/'engine.log'))


if __name__=='__main__':
    cli=argparse.ArgumentParser()
    cli.add_argument('--out',required=True,type=Path)
    cli.add_argument('--quick',action='store_true')
    cli.add_argument('--native-png',action='store_true')
    cli.add_argument('--screen',choices=SCREENS)
    cli.add_argument('--report-only',action='store_true')
    args=cli.parse_args()
    started=time.monotonic()
    folder=args.out.resolve()
    folder.mkdir(parents=True,exist_ok=True)
    cells=[args.screen] if args.screen else [k for k,v in SCREENS.items() if not args.quick or k==v['panel']]
    if not args.report_only: run(folder,cells,args.native_png,PANELS)
    report(folder,cells)
    print('seconds',round(time.monotonic()-started,2))

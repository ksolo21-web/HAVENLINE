#!/usr/bin/env python3
"""Expose the largest remaining isolated MCP contact in each reviewed pose.

The previously highlighted pairs have cleared. This separately locates the
current worst finite-plane context so old camera targets cannot hide a moved
residual. Actual complete geometry is rendered; diagnostic colors are proxies.
"""
import ast
import json
import os
from types import SimpleNamespace
import numpy as np
from review_mcp_web_component import ROOT,BASE,NEW,OLD,OUT,SOURCE,REST,sha,write,ReconstructedSkin,GLB,OfflineMixer,render,sheet


def main():
    report_path=OUT/'numeric-report.json';report=json.loads(report_path.read_text())
    output=OUT/'largest_residuals';output.mkdir(exist_ok=True)
    if(output/'manifest.json').exists():raise FileExistsError(output/'manifest.json')
    first_hit_source=ROOT/'critic_evidence/rig_v05/capture_pip_exposed_views.py'
    tree=ast.parse(first_hit_source.read_text())
    function=[n for n in tree.body if isinstance(n,ast.FunctionDef)and n.name=='first_hit']
    exec(compile(ast.Module(body=function,type_ignores=[]),str(first_hit_source),'exec'),globals())
    model=GLB(SOURCE);mixer=OfflineMixer(model)
    old=ReconstructedSkin(model,OLD/'hand_weights_overlay.npz',OLD/'helper_contract.json')
    new=ReconstructedSkin(model,NEW/'diagnostic_weights.npz',NEW/'diagnostic_helpers.json')
    os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
    def direction(az,el):
        a,e=np.radians([az,el]);return np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)])
    directions=[(az,el,direction(az,el))for el in [-75,-45,-15,15,45,75]for az in range(-180,180,30)]
    cases=[];captures=[]
    for record in report['cases']:
        if record['timeS']is None:continue
        chain=record['chain'];context=max(record['states']['after_mcp_v03']['finiteContexts'],key=lambda c:c['maximum_minority_side_excursion_m']);pair=context['pair']
        _,world=mixer.matrices(*mixer.sample_local('FingerProbe',record['timeS']))
        states={'before_pip_v02':old.evaluate(world),'after_mcp_v03':new.evaluate(world)}
        p=states['after_mcp_v03'][0];tri=p[model.faces];lo=tri.min(1);hi=tri.max(1)
        bary=np.array([[1/3,1/3,1/3],[.8,.1,.1],[.1,.8,.1],[.1,.1,.8]])
        samples=np.concatenate([bary@tri[pair[0]],bary@tri[pair[1]]])
        event=next(e for e in record['states']['after_mcp_v03']['events']if[e['face_a'],e['face_b']]==pair)
        witness=np.array([w['position_m']for w in event['witnesses']]);samples=np.vstack([samples,witness,witness.mean(0)])
        scores=[]
        for az,el,d in directions:
            hits=[first_hit(tri,lo,hi,q,d)for q in samples];visible=[i for i,h in enumerate(hits)if h is None]
            scores.append({'angle':az,'elevation':el,'visibleSampleIds':visible,'hits':hits,'surfaceCount':sum(i<8 for i in visible),'witnessCount':sum(i>=8 for i in visible)})
        ranked=sorted(scores,key=lambda x:(x['witnessCount'],x['surfaceCount']),reverse=True);selected=[ranked[0]]
        for candidate in ranked[1:]:
            if direction(candidate['angle'],candidate['elevation'])@direction(selected[0]['angle'],selected[0]['elevation'])<np.cos(np.radians(35)):
                selected.append(candidate);break
        center=witness.mean(0);images=[]
        ff=np.arange(model.faces.size,dtype=np.uint32).reshape(-1,3);uv=np.full((model.faces.size,2),.5,np.float32)
        uv[pair[0]*3:pair[0]*3+3,0]=.125;uv[pair[1]*3:pair[1]*3+3,0]=.875
        texture=np.full((4,12,3),180,np.uint8);texture[:,:4]=[45,210,225];texture[:,8:]=[240,75,60]
        for state,(p,n)in states.items():
            for i,v in enumerate(selected):
                for diagnostic in [False,True]:
                    material='diagnostic'if diagnostic else'textured'
                    pp=p[model.faces].reshape(-1,3)if diagnostic else p;nn=n[model.faces].reshape(-1,3)if diagnostic else n
                    proxy=SimpleNamespace(path=model.path,faces=ff if diagnostic else model.faces,uv=uv if diagnostic else model.uv,tex=texture if diagnostic else model.tex,pose=lambda *a,p=pp,n=nn,**k:(p,n))
                    path=output/f'{chain}-{state}-{i}-{material}.png'
                    render(proxy,path,angle=v['angle'],elevation=v['elevation'],center=center,span=.018,size=(1000,1000),caption=f'{chain} residual | {state} | {material} | {v["angle"]}/{v["elevation"]}')
                    images.append(path);captures.append({'path':str(path.relative_to(ROOT)),'sha256':sha(path),'chain':chain,'pair':pair,'state':state,'material':material,'camera':{'angle':v['angle'],'elevation':v['elevation'],'center':center.tolist(),'span':.018}})
        sheet(images,output/f'{chain}-largest-residual-before-after.jpg',columns=4,thumb=(500,500))
        cases.append({'chain':chain,'pair':pair,'finiteContext':context,'directionsTested':72,'surfaceSamplesM':samples.tolist(),'selectedViews':selected,'allVisibilityResults':scores})
        print(json.dumps({'chain':chain,'pair':pair,'selected':[(v['angle'],v['elevation'],v['witnessCount'],v['surfaceCount'])for v in selected]}),flush=True)
    manifest={'status':'LARGEST_CURRENT_RESIDUAL_EXPOSED_CAPTURES_PENDING_VISUAL_DISPOSITION','numericReportSha256':sha(report_path),'codeSha256':sha(__file__),'visibilityFunctionSourceSha256':sha(first_hit_source),'cases':cases,'captures':captures,'limitations':'Sampled line-of-sight ranks72 directions using complete geometry. Positive ray distances below0.5micrometres are treated as originating surface only for camera selection, not collision classification. Actual collision events and finite-plane metrics are unchanged.'}
    write(output/'manifest.json',manifest);print(output/'manifest.json',flush=True)


if __name__=='__main__':main()

from pathlib import Path
import sys,json,os,hashlib
import numpy as np
ROOT=Path(__file__).resolve().parents[2];HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'));import render_glb as r
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
m=r.GLB(ROOT/'local_rig/body-trial-v01.glb');out=HERE/'hotspots';out.mkdir(exist_ok=True);files=[];frames=[]
cases=[('bind_rest',None,0),('Walk_neck_stretch',0,.2813793215258368),('Run_neck_stretch',2,.6020618646415238)]
for title,ai,t in cases:
 p,n=m.pose(ai,t)
 for view,ang in [('front',0),('front_quarter',35),('side',90)]:
  fn=out/(title+'_'+view+'.png');r.render(m,fn,angle=ang,elevation=0,animation=ai,time=t,size=(1000,1000),caption=title+' | '+view+' | '+str(round(t,6))+'s',center=np.array([0,.57,0]),span=.85);files.append(fn);frames.append({'title':title,'animation':ai,'time':t,'view':view,'path':str(fn),'witness_vertices':[1446,1548],'witness_positions':p[[1446,1548]].tolist(),'edge_length':float(np.linalg.norm(p[1446]-p[1548]))})
r.sheet(files,out/'neck_stretch_comparison.jpg',columns=3,thumb=(420,420))
(out/'manifest.json').write_text(json.dumps({'candidate_sha256':hashlib.sha256(m.path.read_bytes()).hexdigest(),'frames':frames},indent=2)+'\n')
print(out/'neck_stretch_comparison.jpg')

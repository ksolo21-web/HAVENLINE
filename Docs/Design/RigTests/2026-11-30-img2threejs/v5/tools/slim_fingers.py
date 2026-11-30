"""Finger cross-section slimming (Loom v5 'retopo-lite'). The Meshy fingers sit 1-2 mm apart at rest, so any curl makes
neighbouring side walls cross. Vertices of the four separated finger pieces (and their side-wall copies) are pulled toward
the finger centreline along the hand's lateral axis (Finger1 local x) by factor K, ramped in from the MCP over RAMP so
the web and palm are untouched. Dorsal/palmar thickness, length, UVs, topology and weights are unchanged.
usage: slim_fingers.py <arrays.npz> <rigged glb with final joints> <out.npz> <report.json>   env K (0.85), RAMP (0.010)"""
import sys,os,json,numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
K=float(os.environ.get('K','0.85')); MAXO=float(os.environ.get('MAXO','0.012')); MAXD=float(os.environ.get('MAXD','0.014')); RAMP=float(os.environ.get('RAMP','0.010')); R0=float(os.environ.get('R0','0.0'))
A=dict(np.load(sys.argv[1])); m=load(sys.argv[2]); P=A['P'].copy()
assert len(P)==len(m.P) and np.abs(P-m.P).max()<1e-6
nm=m.nm; dom=m.Jt[np.arange(len(P)),m.W.argmax(1)]
H='/workspace/c1-rig-test/handfix-loom/'
mb=np.load('/workspace/c1-rig-test/meshy2/membership_v2.npz'); keep=np.load(H+'work/compact_keep.npy'); n0=int(keep.sum()); kidx=np.where(keep)[0]
src=A['src']; orig=np.where(src<n0,kidx[np.minimum(src,n0-1)],-1); ok=orig>=0
rep={'K':K,'RAMP':RAMP,'R0':R0,'MAXO':MAXO,'MAXD':MAXD,'fingers':{}}
wel=A['welded']
for s in SIDES:
    for f in FING[:4]:
        si=SIDES.index(s); fi=FING.index(f); ids=[nm.index(f'{s}Hand{f}{k}') for k in (1,2,3,4)]
        mem=np.zeros(len(P),bool); mem[ok]=(mb['lab'][orig[ok]]==fi)&(mb['side'][orig[ok]]==si)
        v=np.where(mem|((~ok)&np.isin(dom,ids)))[0]
        pts=np.stack([m.jw[f'{s}Hand{f}{k}'] for k in (1,2,3,4)])
        x=m.jframe[f'{s}Hand{f}1'][:,0]; x/=np.linalg.norm(x)
        best=np.full(len(v),np.inf); C=np.zeros((len(v),3)); T=np.zeros(len(v)); cum=0
        for k in range(3):
            a,b=pts[k],pts[k+1]; L=np.linalg.norm(b-a); u=(b-a)/L
            sp=(P[v]-a)@u; sc=np.clip(sp,-np.inf if k==0 else 0,np.inf if k==2 else L); c=a+np.outer(sc,u)
            d=np.linalg.norm(P[v]-c,axis=1); bb=d<best; best[bb]=d[bb]; C[bb]=c[bb]; T[bb]=cum+sc[bb]; cum+=L
        ramp=np.clip((T-R0)/RAMP,0,1); ramp=ramp*ramp*(3-2*ramp)
        o0=(P[v]-C)@x; ramp*= (np.abs(o0)<MAXO)&(best<MAXD)
        o=(P[v]-C)@x; P[v]-= ((1-K)*ramp*o)[:,None]*x[None]
        rep['fingers'][f'{s}{f}']={'verts':int(len(v)),'max_move_mm':round(float(np.abs((1-K)*ramp*o).max()*1000),2),'moved_verts':int((ramp>0).sum()),'lat_p5_p95_mm':np.round(np.percentile(o0,[5,95])*1000,1).tolist(),'dist_p95_mm':round(float(np.percentile(best,95)*1000),1),'width_mm_before':round(float(np.ptp(o[ramp>0.99])*1000),1) if (ramp>0.99).any() else None}
# keep welded seam copies coincident
for g in np.unique(wel):
    pass
grp={}
order=np.argsort(wel,kind='stable'); ws=wel[order]; first=np.r_[True,ws[1:]!=ws[:-1]]; ref=order[np.maximum.accumulate(np.where(first,np.arange(len(ws)),0))]
P[order]=P[ref]
A['P']=P.astype(np.float32); np.savez(sys.argv[3],**A); json.dump(rep,open(sys.argv[4],'w'),indent=1)
print(json.dumps(rep['fingers']))

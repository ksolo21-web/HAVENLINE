"""Hand retopology (Loom v6 attempt): insert edge loops across every finger at the MCP, PIP and DIP knuckles.
Each loop is a plane cut perpendicular to the finger axis (bisector of the two phalanx directions) at offsets OFFS mm
around the relocated joint. All triangles of that finger (dominant bone in its own chain, within RAD of the axis)
that cross the plane are split; neighbouring triangles that share a split edge are split conformingly (1->2), so there
are no T-junctions or cracks. New vertices: position/normal/UV linear along the edge, skin weights blended (rigfix.py
re-derives finger weights afterwards), src = nearer endpoint (keeps finger-piece membership), new welded id shared by
UV-seam copies. usage: retopo_loops.py <base arrays.npz> <dominance arrays.npz> <rigged glb with relocated joints>
<out.npz> <report.json>   env OFFS (mm, default "-4,0,4"), RAD (m, 0.014), JOINTS (default "1,2,3" = MCP,PIP,DIP)"""
import sys, os, json, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
A=dict(np.load(sys.argv[1])); D=np.load(sys.argv[2]); m=load(sys.argv[3])
OFFS=[float(x)/1000 for x in os.environ.get('OFFS','-4,0,4').split(',')]; RAD=float(os.environ.get('RAD','0.014'))
JS=[int(x) for x in os.environ.get('JOINTS','1,2,3').split(',')]
nm=[n.replace('mixamorig:','') for n in m.nm]; bi={n:i for i,n in enumerate(nm)}
dom0=D['J'][np.arange(len(D['P'])),D['W'].argmax(1)]
P=A['P'].astype(np.float64); N=A['N'].astype(np.float64); UV=A['UV'].astype(np.float64)
J=A['J'].astype(np.int64); W=A['W'].astype(np.float64); F=A['F'].astype(np.int64)
src=A['src'].astype(np.int64); wel=A['welded'].astype(np.int64); rf=A['region_f'].astype(np.int64)
dom=np.r_[dom0]; nF0=len(F); rep={'planes':0,'tris_split':0}
JWN={k.replace('mixamorig:',''):v for k,v in m.jw.items()}
def jw(n): return np.asarray(JWN[n],float)
for side in ('Left','Right'):
    for fg in ('Index','Middle','Ring','Pinky'):
        chain={bi[f'{side}Hand{fg}{k}'] for k in (1,2,3)}
        Jp=[jw(f'{side}Hand{fg}{k}') for k in (1,2,3,4)]
        for jk in JS:
            c=Jp[jk-1]
            if jk==1: d=Jp[1]-Jp[0]
            else: d=(Jp[jk-1]-Jp[jk-2])/np.linalg.norm(Jp[jk-1]-Jp[jk-2])+(Jp[jk]-Jp[jk-1])/np.linalg.norm(Jp[jk]-Jp[jk-1])
            d/=np.linalg.norm(d)
            allowed=set(chain)|({bi[f'{side}Hand']} if jk==1 else set())
            for o in OFFS:
                p0=c+o*d; s=(P-p0)@d
                r=np.linalg.norm((P-c)-np.outer((P-c)@d,d),axis=1)
                infg=np.isin(dom,list(chain)); okv=np.isin(dom,list(allowed))&(r<RAD)
                tri_ok=okv[F].all(1)&infg[F].any(1)
                sv=s[F]; cross=tri_ok&(sv.min(1)<-1e-6)&(sv.max(1)>1e-6)
                # split edges keyed by welded pair, with sliver guard
                E=set()
                for f in np.where(cross)[0]:
                    for a,b in ((0,1),(1,2),(2,0)):
                        va,vb=F[f,a],F[f,b]; sa,sb=s[va],s[vb]
                        if sa*sb<0:
                            t=sa/(sa-sb)
                            if 0.12<t<0.88: E.add(tuple(sorted((wel[va],wel[vb]))))
                if not E: continue
                rep['planes']+=1
                newv={}; add={'P':[],'N':[],'UV':[],'J':[],'W':[],'src':[],'wel':[],'dom':[]}; NV=[len(P)]
                welnew={}
                def mid(va,vb):
                    k=(va,vb) if va<vb else (vb,va)
                    if k in newv: return newv[k]
                    sa,sb=s[k[0]],s[k[1]]; t=sa/(sa-sb)
                    add['P'].append(P[k[0]]*(1-t)+P[k[1]]*t)
                    n_=N[k[0]]*(1-t)+N[k[1]]*t; add['N'].append(n_/(np.linalg.norm(n_)+1e-12))
                    add['UV'].append(UV[k[0]]*(1-t)+UV[k[1]]*t)
                    ws={}
                    for v,wt in ((k[0],1-t),(k[1],t)):
                        for j,w in zip(J[v],W[v]): ws[j]=ws.get(j,0)+w*wt
                    top=sorted(ws.items(),key=lambda x:-x[1])[:4]; tot=sum(w for _,w in top)
                    jj=[j for j,_ in top]+[0]*(4-len(top)); ww=[w/tot for _,w in top]+[0]*(4-len(top))
                    add['J'].append(jj); add['W'].append(ww)
                    near=k[0] if t<0.5 else k[1]; add['src'].append(src[near]); add['dom'].append(dom[near])
                    wk=tuple(sorted((wel[k[0]],wel[k[1]])))
                    if wk not in welnew: welnew[wk]=int(wel.max())+1+len(welnew)
                    add['wel'].append(welnew[wk]); newv[k]=NV[0]; NV[0]+=1; return newv[k]
                NF=[]; NR=[]; keep=np.ones(len(F),bool)
                for f in range(len(F)):
                    tri=F[f]; hits=[i for i,(a,b) in enumerate(((0,1),(1,2),(2,0))) if tuple(sorted((wel[tri[a]],wel[tri[b]]))) in E]
                    if not hits: continue
                    keep[f]=False; rep['tris_split']+=1
                    if len(hits)==1:
                        i=hits[0]; a,b,cc=tri[i],tri[(i+1)%3],tri[(i+2)%3]; mm=mid(a,b)
                        NF+= [[a,mm,cc],[mm,b,cc]]; NR+=[rf[f]]*2
                    else:
                        # the vertex shared by the two split edges is alone on its side
                        i=({0,1,2}-{(h+2)%3 for h in hits}).pop() if False else None
                        e0,e1=hits; shared=({e0,(e0+1)%3}&{e1,(e1+1)%3}).pop()
                        a=tri[shared]; b=tri[(shared+1)%3]; cc=tri[(shared+2)%3]
                        mab=mid(a,b); mca=mid(cc,a)
                        NF+=[[a,mab,mca],[mab,b,cc],[mab,cc,mca]]; NR+=[rf[f]]*3
                if add['P']:
                    P=np.r_[P,np.array(add['P'])]; N=np.r_[N,np.array(add['N'])]; UV=np.r_[UV,np.array(add['UV'])]
                    J=np.r_[J,np.array(add['J'])]; W=np.r_[W,np.array(add['W'])]; src=np.r_[src,np.array(add['src'])]
                    wel=np.r_[wel,np.array(add['wel'])]; dom=np.r_[dom,np.array(add['dom'])]
                F=np.r_[F[keep],np.array(NF,np.int64)]; rf=np.r_[rf[keep],np.array(NR,np.int64)]
out={'P':P.astype(np.float32),'N':N.astype(np.float32),'UV':UV.astype(np.float32),'J':J.astype(A['J'].dtype),'W':W.astype(np.float32),
     'F':F.astype(A['F'].dtype),'src':src.astype(A['src'].dtype),'welded':wel.astype(A['welded'].dtype),'region_f':rf.astype(A['region_f'].dtype)}
np.savez(sys.argv[4],**out)
rep.update({'offs_mm':[o*1000 for o in OFFS],'rad_m':RAD,'joints':JS,'tris_before':int(nF0),'tris_after':int(len(F)),'verts_before':int(len(A['P'])),'verts_after':int(len(P))})
json.dump(rep,open(sys.argv[5],'w'),indent=1); print(rep)

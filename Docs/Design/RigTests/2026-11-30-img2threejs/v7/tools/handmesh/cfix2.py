"""greedy crease fix. usage: cfix2.py arr_in side pose.json arr_out iters"""
import sys,json,time,copy; sys.path.insert(0,'/tmp/c1dbg/hm'); from hm import *; from crease import *
ai,side,pj,ao=sys.argv[1:5]; it=int(sys.argv[5])
A=dict(np.load(ai)); h=HM(A); pose=json.load(open(pj)); from posebuild import full_pose; P=full_pose(side,pose)
ws=WS(A,h.m)
def count():
    h.set(ws.arrays()); r=h.fist(P,side,full=False); cre,non=classify(h,side,r['new_list']); non=[x for x in non if 'Thumb' not in x[2]+x[3]]; return len(cre)+len(non),cre+non
cur,pl=count(); print('start',cur,flush=True)
for k in range(it):
    if cur==0: break
    vids=np.unique(np.concatenate([h.m.F[[a,b]].ravel() for a,b,_,_ in pl])); wids=np.unique(ws.wk[vids]); improved=False
    for lam,ring in [(0.5,0),(0.5,1),(0.8,1),(0.5,2)]:
        D0=ws.D.copy(); T0=ws.touched.copy(); ws.smooth(wids,lam=lam,ring=ring); n,pl2=count()
        if n<cur: cur,pl=n,pl2; improved=True; print(k,lam,ring,'->',n,flush=True); break
        ws.D=D0; ws.touched=T0
    if not improved: print('no improvement',[(x,y) for _,_,x,y in pl]); break
h.set(ws.arrays()); np.savez(ao,**ws.arrays())
r=h.fist(P,side); print('final new',r['new'],{a:round(b,2) for a,b in r['gaps'].items()},round(r['uv_rest'],2),round(r['uv_pose'],2))

"""usage: cfix.py arr_in.npz side pose.json arr_out.npz [iters]"""
import sys,json,time; sys.path.insert(0,'/tmp/c1dbg/hm'); from hm import *; from crease import *
ai,side,pj,ao=sys.argv[1:5]; it=int(sys.argv[5]) if len(sys.argv)>5 else 40
A=dict(np.load(ai)); h=HM(A); pose=json.load(open(pj)); thumb=pose.get('thumb',{}); P=fpose(side,{f:tuple(v) for f,v in pose['pose'].items()},thumb)
ws=WS(A,h.m); t0=time.time()
for k in range(it):
    h.set(ws.arrays()); r=h.fist(P,side); cre,non=classify(h,side,r['new_list'])
    print(k,'cre',len(cre),'non',len(non),'uv',round(r['uv_rest'],2),round(r['uv_pose'],2),{a:round(b,2) for a,b in r['gaps'].items()},round(time.time()-t0),flush=True)
    if not cre: break
    vids=np.unique(np.concatenate([h.m.F[[a,b]].ravel() for a,b,_,_ in cre])); ws.smooth(np.unique(ws.wk[vids]),lam=0.5,ring=1)
np.savez(ao,**ws.arrays())

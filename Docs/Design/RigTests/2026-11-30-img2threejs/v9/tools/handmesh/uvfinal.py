import sys,json; sys.path.insert(0,'/tmp/c1dbg/hm'); from hm import *; from uvrelax import *; from posebuild import full_pose
A=dict(np.load('/tmp/c1dbg/hm/arrR_6.npz')); h=HM(A); m=h.m; F=m.F; lab=islands(F,len(m.P)); UV=m.UV.copy(); rep={}
for side,pf in [('Left','final_Left2'),('Right','final_Right')]:
    d=json.load(open(f'/tmp/c1dbg/hm/{pf}.json')); X=m.skin(full_pose(side,d)); S=h.sets(side); HF=S['HF']
    faces=np.where(np.isin(lab,np.unique(lab[HF])))[0]; ex=0.4
    _,dd0=sig(h.P0,UV,F[faces]); maj=np.ones(len(faces))
    for i in np.unique(lab[faces]): k=lab[faces]==i; maj[k]=np.sign(np.nansum(np.sign(dd0[k])))
    for it in range(40):
        a,_=sig(h.P0,UV,F[HF]); T=np.nanpercentile(a,99)*{'Left':0.8,'Right':0.85}[side]
        sr,dr=sig(h.P0,UV,F[faces]); sp_,_=sig(X,UV,F[faces]); scale=np.nan_to_num(np.maximum(1,sp_/T),nan=1.0)**ex
        fw=1+30*(np.abs(dr)<0.1*np.median(np.abs(dr))); scale=np.where(np.abs(dr)<0.1*np.median(np.abs(dr)),1.0,scale); UVs=solve_free(UV,F,faces,scale,lab,fw); al=1.0
        while al>1e-3:
            UV2=UV+al*(UVs-UV); _,d2=sig(h.P0,UV2,F[faces]); flips=int(((np.sign(d2)!=maj)&(np.sign(dr)==maj)&(np.abs(dr)>2e-8)).sum())
            if not flips: break
            al*=0.5
        if flips:
            bad=np.where((np.sign(d2)!=np.sign(dr))&(np.abs(dr)>2e-8))[0]; print('stuck',it,faces[bad],dr[bad],'median |det|',np.median(np.abs(dr))); break
        UV=UV2; a,_=sig(h.P0,UV,F[HF]); b,_=sig(X,UV,F[HF]); ra,pb=np.nanpercentile(a,99),np.nanpercentile(b,99)
        if round(pb,1)<=round(ra,1)-{'Left':0.7,'Right':0.3}[side] and it>=10: break
    _,d0=sig(h.P0,m.UV,F[faces]); _,d1=sig(h.P0,UV,F[faces]); tiny=int(((np.sign(d0)!=np.sign(d1))).sum()); folded_before=int((np.sign(d0)!=maj).sum()); folded_after=int((np.sign(d1)!=maj).sum())
    rep[side]={'iters':it+1,'rest_p99':round(float(ra),2),'pose_p99':round(float(pb),2),'faces':int(len(faces)),'islands':int(len(np.unique(lab[HF]))),'sign_changed_faces':tiny,'folded_before':folded_before,'folded_after':folded_after}
    print(side,rep[side],flush=True)
A['UV']=UV; np.savez('/tmp/c1dbg/hm/arr_v7pre.npz',**A); json.dump(rep,open('/tmp/c1dbg/hm/uvfinal.json','w'))

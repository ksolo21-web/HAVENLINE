import sys,json,os,hashlib; sys.path.insert(0,'/tmp/c1dbg/hm'); import numpy as np; from PIL import Image; from rebake import *; from uvrelax import islands
SRC='/workspace/c1-rig-test/handfix-loom/mobile_work/atlas_v5b/'; OUT=os.environ.get('BAKE_OUT','/workspace/c1-rig-test/handfix-loom/mobile_work/atlas_v7/'); os.makedirs(OUT,exist_ok=True)
B=dict(np.load('/tmp/c1dbg/hm/arr_v7uv.npz')); F=B['F']; UVn=B['UV']; UVo=dict(np.load('/tmp/c1dbg/hm/arrR_6.npz'))['UV']; P=B['P']
moved=np.where(np.abs(UVn-UVo).max(1)>1e-9)[0]; lab=islands(F,len(UVn)); mi=np.unique(lab[np.where(np.isin(F,moved).any(1))[0]]); relaxed=np.where(np.isin(lab,mi))[0]
others=np.setdiff1d(np.arange(len(F)),relaxed); rep={}
for name,normal in [('atlas_base',False),('atlas_mr',False),('atlas_nrm',True)]:
    img=np.asarray(Image.open(SRC+name+'.png').convert('RGB')); R=img.shape[0]
    om=coverage(UVo,F,others,R)>=0
    out,cov=transfer(img,UVo,UVn,F,relaxed,P=P,normal=normal,dil=int(os.environ.get('DIL','4')),others_mask=om)
    # never overwrite texels that belong to other islands
    out[om]=img[om]
    Image.fromarray(out).save(OUT+name+'.png'); rep[name]={'changed_px':int((out!=img).any(2).sum()),'res':R}
    print(name,rep[name],flush=True)
json.dump(rep,open(OUT+'bake_report.json','w'))

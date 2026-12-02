import sys,hashlib,json,numpy as np,pygltflib
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts'); from mobile_common import acc
seen={}
for p in sys.argv[1:]:
    b=open(p,'rb').read(); h=hashlib.sha256(b).hexdigest()
    if h in seen: print('  same as',seen[h],':',p); continue
    seen[h]=p; g=pygltflib.GLTF2().load(p); blob=g.binary_blob()
    V=np.concatenate([acc(g,blob,pr.attributes.POSITION) for m in g.meshes for pr in m.primitives])
    lo,hi=V.min(0),V.max(0); ax=int(np.argmax(hi-lo)); o=[i for i in range(3) if i!=ax]
    # handle section: median of section width over middle 30-60% along long axis
    ws=[]
    for f in np.linspace(.25,.6,8):
        y=lo[ax]+f*(hi[ax]-lo[ax]); s=V[np.abs(V[:,ax]-y)<0.004*(hi[ax]-lo[ax])]
        if len(s)>3: ws.append((s[:,o].max(0)-s[:,o].min(0)))
    ws=np.array(ws)
    print(json.dumps({'path':p,'sha256':h,'bytes':len(b),'generator':g.asset.generator,'tris':int(sum(acc(g,blob,pr.indices).size//3 for m in g.meshes for pr in m.primitives)),'bbox_m':np.round(hi-lo,3).tolist(),'long_axis':'xyz'[ax],'section_w_mm_min_median':[np.round(ws.min(0)*1000,1).tolist(),np.round(np.median(ws,0)*1000,1).tolist()] if len(ws) else None}))

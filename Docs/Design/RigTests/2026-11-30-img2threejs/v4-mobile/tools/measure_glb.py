"""Measure an exported GLB directly (no assumptions): triangles, vertices, primitives (= draw calls per instance
without shadows), materials, textures (decoded dims, mime, bytes, GPU estimate incl. mips), bones, animations, file size.
usage: measure_glb.py <out.json> <glb>..."""
import sys, json, hashlib, io, os, numpy as np, pygltflib
from PIL import Image
out={}
for path in sys.argv[2:]:
    g=pygltflib.GLTF2().load(path); blob=g.binary_blob(); raw=open(path,'rb').read()
    tris=verts=prims=0; per=[]
    for me in g.meshes:
        for p in me.primitives:
            nv=g.accessors[p.attributes.POSITION].count
            nt=(g.accessors[p.indices].count if p.indices is not None else nv)//3 if (p.mode in (None,4)) else None
            tris+=nt; verts+=nv; prims+=1; per.append({'mesh':me.name,'material':p.material,'tris':nt,'verts':nv,
               'attributes':[k for k,v in p.attributes.__dict__.items() if v is not None]})
    texs=[]; gpu=0
    for i,im in enumerate(g.images):
        bv=g.bufferViews[im.bufferView]; b=blob[(bv.byteOffset or 0):(bv.byteOffset or 0)+bv.byteLength]
        I=Image.open(io.BytesIO(b)); w,h=I.size; est=int(w*h*4*4/3)  # RGBA8 uncompressed + mips
        gpu+=est; texs.append({'image':i,'name':im.name,'mime':im.mimeType,'w':w,'h':h,'mode':I.mode,'bytes_in_glb':bv.byteLength,'gpu_rgba8_mips_bytes':est})
    usage={}
    for mi,mat in enumerate(g.materials):
        pb=mat.pbrMetallicRoughness
        for k,t in (('baseColor',pb.baseColorTexture if pb else None),('metallicRoughness',pb.metallicRoughnessTexture if pb else None),('normal',mat.normalTexture),('occlusion',mat.occlusionTexture),('emissive',mat.emissiveTexture)):
            if t is not None: usage[f'material{mi}.{k}']=g.textures[t.index].source
    anims=[]
    for a in g.animations:
        tmax=max(float(g.accessors[s.input].max[0]) for s in a.samplers); anims.append({'name':a.name,'duration_s':round(tmax,4),'channels':len(a.channels)})
    out[os.path.basename(path)]={'sha256':hashlib.sha256(raw).hexdigest(),'file_bytes':len(raw),'triangles':tris,'vertices':verts,
        'primitives':prims,'draw_calls_per_instance_no_shadow':prims,'materials':len(g.materials),
        'material_names':[m.name for m in g.materials],'double_sided':[bool(m.doubleSided) for m in g.materials],
        'textures':texs,'texture_usage':usage,'texture_gpu_estimate_MiB_rgba8_mips':round(gpu/2**20,2),
        'bones':sum(len(s.joints) for s in g.skins),'skins':len(g.skins),'animations':anims,'primitives_detail':per}
json.dump(out,open(sys.argv[1],'w'),indent=1)
for k,v in out.items(): print(k,v['file_bytes'],v['triangles'],v['vertices'],v['primitives'],v['materials'],[(t['w'],t['h'],t['mime']) for t in v['textures']],v['texture_gpu_estimate_MiB_rgba8_mips'],v['bones'],[(a['name'],a['duration_s']) for a in v['animations']])

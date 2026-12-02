"""swap_img.py in.glb img_index new.png out.glb  (mime->image/png)"""
import sys,json,struct
i,idx,png,o=sys.argv[1:5]; idx=int(idx)
d=open(i,'rb').read(); jl=struct.unpack('<I',d[12:16])[0]; J=json.loads(d[20:20+jl]); bo=20+jl+8; B=d[bo:bo+struct.unpack('<I',d[20+jl:24+jl])[0]]
new=open(png,'rb').read(); bvs=J['bufferViews']; tgt=J['images'][idx]['bufferView']
out=bytearray()
for n,bv in enumerate(bvs):
    while len(out)%4: out+=b'\0'
    data=new if n==tgt else B[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']]
    bv['byteOffset']=len(out); bv['byteLength']=len(data); out+=data
while len(out)%4: out+=b'\0'
J['buffers'][0]['byteLength']=len(out); J['images'][idx]['mimeType']='image/png'
js=json.dumps(J,separators=(',',':')).encode(); js+=b' '*((-len(js))%4)
tot=12+8+len(js)+8+len(out)
open(o,'wb').write(struct.pack('<III',0x46546C67,2,tot)+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(out),0x004E4942)+bytes(out))

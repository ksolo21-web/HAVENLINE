from pathlib import Path
import json,struct,hashlib,sys
import numpy as np
if len(sys.argv) != 3:
    raise SystemExit('Usage: python Retriangulate-source-cuff.py ORIGINAL.glb REPAIRED.glb')
source = Path(sys.argv[1])
output = Path(sys.argv[2])
if source.resolve() == output.resolve():
    raise SystemExit('Choose a separate output file.')
raw=source.read_bytes()
length=struct.unpack_from('<I',raw,12)[0]; scene=json.loads(raw[20:20+length]); blob=bytearray(raw[28+length:])
pr=scene['meshes'][0]['primitives'][0];a=scene['accessors'][pr['indices']]; view=scene['bufferViews'][a['bufferView']]
start=view['byteOffset'];end=start+view['byteLength']; faces=np.frombuffer(blob[start:end],'<u2').copy().reshape(-1,3)
assert faces[14928].tolist()==[6958,14711,14712]
assert faces[22531].tolist()==[17450,17451,17452]
# Remove the overlapping sliver that crosses the cuff's rim, then close both sides of the existing cream face.
faces[14928]=[447,6958,14711]
faces=np.vstack((faces,np.array([[14711,14712,448]],'<u2')))
pad=8
pile=faces.astype('<u2').tobytes(); assert len(pile)-view['byteLength']==6
blob[start:end]=pile+b'\0\0'
for v in scene['bufferViews']:
 if v is not view and v.get('byteOffset',0)>=end: v['byteOffset']+=pad
a['count']+=3;view['byteLength']+=6;scene['buffers'][0]['byteLength']+=pad
text=json.dumps(scene,separators=(',',':')).encode();text+=b' '*(-len(text)%4)
blob+=b'\0'*(-len(blob)%4)
out=struct.pack('<4sII',b'glTF',2,28+len(text)+len(blob))+struct.pack('<I4s',len(text),b'JSON')+text+struct.pack('<I4s',len(blob),b'BIN\0')+blob
output.write_bytes(out)
print(len(raw),len(out),hashlib.sha256(out).hexdigest())

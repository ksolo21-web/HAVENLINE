"""Loom v5: remove leftover vivid orange / red specks on coat-height triangles (y 0.6-1.45 m, body or belt region).
Within the UV footprint (+2 px) of every such triangle, texels that are vivid orange or red become coat blue (value kept);
texels also used by face/head, hands, neck (y>1.45) or boot/leg (y<0.6) triangles are left alone.
usage: paint_specks.py <arrays.npz> <atlas png in/out> <report.json>"""
import sys, json, numpy as np, colorsys
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation
A=np.load(sys.argv[1]); P,F,UV,rf=A['P'],A['F'],A['UV'],A['region_f']
im=np.asarray(Image.open(sys.argv[2]).convert('RGB')).copy(); S=im.shape[0]; f32=im.astype(float)/255
cy=P[F][:,:,1].mean(1)
ws=np.array([[1/3,1/3,1/3],[.6,.2,.2],[.2,.6,.2],[.2,.2,.6],[.8,.1,.1],[.1,.8,.1],[.1,.1,.8]])
pts=np.einsum('kj,fjc->fkc',ws,UV[F]); px=np.clip((pts*S).astype(int),0,S-1); C=f32[px[...,1],px[...,0]]
def bad(c): return ((c[...,0]>0.7)&(c[...,1]<0.45)&(c[...,2]<0.2))|((c[...,0]>0.5)&(c[...,1]<0.3)&(c[...,2]<0.3)&(c[...,0]>c[...,1]+0.25))
coat=np.isin(rf,[0,2])&(cy>0.6)&(cy<1.45)
def muted(c): return (c[...,0]>c[...,2]+0.05)&(c[...,0]>c[...,1]+0.08)&(c[...,1]<0.45)&(c[...,0]>0.2)   # rust-red pocket dots
MUT=(rf==0)&(cy>0.9)&(cy<1.45)
fs=np.where(coat&bad(C).any(1))[0]; fm=np.where(MUT&muted(C).any(1))[0]
def rast(faces,grow):
    m=Image.new('L',(S,S),0); d=ImageDraw.Draw(m)
    for f in faces: d.polygon([tuple(x) for x in UV[F[f]]*S],fill=255)
    m=np.asarray(m)>0
    return binary_dilation(m,iterations=grow) if grow else m
mk=rast(fs,2); prot=rast(np.where(~coat)[0],0)
tex=(mk&~prot&bad(f32))|(rast(fm,1)&~prot&muted(f32))
mx=f32.max(2); tgt=np.array([4,89,175.])/255; tv=tgt.max()
new=(tgt[None,:]*np.clip(mx[tex]/0.85,0.5,1.1)[:,None]/tv*tv)
im[tex]=np.clip(new*255,0,255).astype(np.uint8); Image.fromarray(im).save(sys.argv[2])
rep={'faces':int(len(fs)),'muted_red_faces':int(len(fm)),'texels_recoloured':int(tex.sum())}; json.dump(rep,open(sys.argv[3],'w'),indent=1); print(rep)

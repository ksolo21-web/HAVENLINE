"""Loom texture transfer for relaxed hand UV islands + overlap check."""
import numpy as np
from PIL import Image
def raster(tri_px):
    """tri_px (3,2) pixel coords (x right, y down, texel centres at +0.5). yields (ys,xs,bary(n,3))"""
    mn=np.floor(tri_px.min(0)).astype(int); mx=np.ceil(tri_px.max(0)).astype(int)
    xs,ys=np.meshgrid(np.arange(mn[0],mx[0]+1),np.arange(mn[1],mx[1]+1)); p=np.stack([xs.ravel()+0.5,ys.ravel()+0.5],1)
    a,b,c=tri_px; v0=b-a; v1=c-a; v2=p-a; d=v0[0]*v1[1]-v0[1]*v1[0]
    if abs(d)<1e-12: return None
    l1=(v2[:,0]*v1[1]-v2[:,1]*v1[0])/d; l2=(v0[0]*v2[:,1]-v0[1]*v2[:,0])/d; l0=1-l1-l2
    ins=(l0>=-1e-6)&(l1>=-1e-6)&(l2>=-1e-6)
    return ys.ravel()[ins],xs.ravel()[ins],np.stack([l0,l1,l2],1)[ins]
def topx(uv,R): return np.stack([uv[...,0]*R,uv[...,1]*R],-1)   # glTF uv: v down = image row
def coverage(UV,F,faces,R):
    m=np.zeros((R,R),np.int32)-1
    for f in faces:
        r=raster(topx(UV[F[f]],R))
        if r is None: continue
        ys,xs,_=r; ok=(ys>=0)&(ys<R)&(xs>=0)&(xs<R); m[ys[ok],xs[ok]]=f
    return m
def bilinear(img,px):
    H,W=img.shape[:2]; x=np.clip(px[:,0]-0.5,0,W-1); y=np.clip(px[:,1]-0.5,0,H-1); x0=np.floor(x).astype(int); y0=np.floor(y).astype(int); x1=np.minimum(x0+1,W-1); y1=np.minimum(y0+1,H-1); fx=(x-x0)[:,None]; fy=(y-y0)[:,None]
    return img[y0,x0]*(1-fx)*(1-fy)+img[y0,x1]*fx*(1-fy)+img[y1,x0]*(1-fx)*fy+img[y1,x1]*fx*fy
def tb(P,UV,F):
    T=P[F]; U=UV[F]; d1=T[:,1]-T[:,0]; d2=T[:,2]-T[:,0]; u1=U[:,1]-U[:,0]; u2=U[:,2]-U[:,0]
    det=u1[:,0]*u2[:,1]-u1[:,1]*u2[:,0]; det=np.where(np.abs(det)<1e-15,1e-15,det)
    Tg=(d1*u2[:,1:2]-d2*u1[:,1:2])/det[:,None]; Bt=(d2*u1[:,0:1]-d1*u2[:,0:1])/det[:,None]
    N=np.cross(d1,d2); N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-15)
    Tg=Tg-(Tg*N).sum(1,keepdims=True)*N; Tg/=np.maximum(np.linalg.norm(Tg,axis=1,keepdims=True),1e-15)
    Bt=Bt-(Bt*N).sum(1,keepdims=True)*N-(Bt*Tg).sum(1,keepdims=True)*Tg; Bt/=np.maximum(np.linalg.norm(Bt,axis=1,keepdims=True),1e-15)
    return Tg,Bt
def transfer(img,UVold,UVnew,F,faces,P=None,normal=False,dil=4,others_mask=None):
    R=img.shape[0]; out=img.copy(); cov=np.zeros(img.shape[:2],bool); src=img.astype(np.float64)
    if normal: To,Bo=tb(P,UVold,F[faces]); Tn,Bn=tb(P,UVnew,F[faces])
    for k,f in enumerate(faces):
        r=raster(topx(UVnew[F[f]],R))
        if r is None: continue
        ys,xs,bc=r; ok=(ys>=0)&(ys<R)&(xs>=0)&(xs<R); ys,xs,bc=ys[ok],xs[ok],bc[ok]
        if len(ys)==0: continue
        po=bc@topx(UVold[F[f]],R); col=bilinear(src,po)
        if normal:
            v=col/255*2-1; Q=np.array([[Tn[k]@To[k],Tn[k]@Bo[k]],[Bn[k]@To[k],Bn[k]@Bo[k]]])
            # image green = +B or -B convention cancels since the same convention is used for old and new
            xy=v[:,:2]@Q.T; v=np.c_[xy,v[:,2]]; v/=np.maximum(np.linalg.norm(v,axis=1,keepdims=True),1e-9); col=(v+1)/2*255
        out[ys,xs]=np.clip(np.round(col),0,255).astype(img.dtype); cov[ys,xs]=True
    # dilate into pixels not covered by other islands
    from scipy import ndimage
    free=~cov if others_mask is None else (~cov)&(~others_mask)
    cur=cov.copy()
    for _ in range(dil):
        grown=ndimage.binary_dilation(cur)&free&~cur
        if not grown.any(): break
        idx=ndimage.distance_transform_edt(~cur,return_distances=False,return_indices=True)
        out[grown]=out[idx[0][grown],idx[1][grown]]; cur|=grown
    return out,cov

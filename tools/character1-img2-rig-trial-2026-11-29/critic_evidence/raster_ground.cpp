#include <cmath>
#include <algorithm>
#include <vector>
#include <limits>
#include <cstdint>
extern "C" void raster(int W,int H,int NV,const float *p,const float *norm,const float *uv,int NT,const uint32_t *idx,int TW,int TH,const unsigned char *tex,unsigned char *out){
 std::vector<float> depth(W*H,std::numeric_limits<float>::infinity());
 // Caller supplies the ground-projected background; triangles depth-test over it.
 float light[3]={0.35f,0.80f,0.48f};
 for(int t=0;t<NT;t++){
  auto a=idx[t*3],b=idx[t*3+1],c=idx[t*3+2];
  float ax=p[3*a],ay=p[3*a+1],bx=p[3*b],by=p[3*b+1],cx=p[3*c],cy=p[3*c+1];
  float d=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy);if(std::abs(d)<1e-6)continue;
  int x0=std::max(0,(int)std::floor(std::min({ax,bx,cx}))),x1=std::min(W-1,(int)std::ceil(std::max({ax,bx,cx})));
  int y0=std::max(0,(int)std::floor(std::min({ay,by,cy}))),y1=std::min(H-1,(int)std::ceil(std::max({ay,by,cy})));
  for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){
   float s=((by-cy)*(x+0.5f-cx)+(cx-bx)*(y+0.5f-cy))/d;
   float v=((cy-ay)*(x+0.5f-cx)+(ax-cx)*(y+0.5f-cy))/d;float w=1-s-v;
   if(s<-1e-5||v<-1e-5||w<-1e-5)continue;
   float z=s*p[a*3+2]+v*p[b*3+2]+w*p[c*3+2];int at=y*W+x;if(z>=depth[at])continue;depth[at]=z;
   float n[3];for(int j=0;j<3;j++)n[j]=s*norm[a*3+j]+v*norm[b*3+j]+w*norm[c*3+j];float len=std::sqrt(n[0]*n[0]+n[1]*n[1]+n[2]*n[2]);for(float &f:n)f/=std::max(len,0.0001f);
   float lam=std::max(0.f,n[0]*light[0]+n[1]*light[1]+n[2]*light[2]);float shade=0.52f+0.40f*lam+0.08f*std::max(0.f,-n[0]);
   float u=s*uv[a*2]+v*uv[b*2]+w*uv[c*2],q=s*uv[a*2+1]+v*uv[b*2+1]+w*uv[c*2+1];u=u-std::floor(u);q=q-std::floor(q);
   float tx=std::clamp(u*TW-0.5f,0.f,float(TW-1)),ty=std::clamp(q*TH-0.5f,0.f,float(TH-1));int xi=(int)tx,yi=(int)ty,xj=std::min(xi+1,TW-1),yj=std::min(yi+1,TH-1);float fx=tx-xi,fy=ty-yi;
   for(int j=0;j<3;j++){float col=(1-fy)*((1-fx)*tex[3*(yi*TW+xi)+j]+fx*tex[3*(yi*TW+xj)+j])+fy*((1-fx)*tex[3*(yj*TW+xi)+j]+fx*tex[3*(yj*TW+xj)+j]);out[3*at+j]=(unsigned char)std::clamp(col*shade,0.f,255.f);}
  }
 }
}

#include <algorithm>
#include <cmath>
#include <vector>
struct V{double a[3];};
struct T{V p[3];};
static V sub(V a,V b){return {{a.a[0]-b.a[0],a.a[1]-b.a[1],a.a[2]-b.a[2]}};}
static V cross(V a,V b){return {{a.a[1]*b.a[2]-a.a[2]*b.a[1],a.a[2]*b.a[0]-a.a[0]*b.a[2],a.a[0]*b.a[1]-a.a[1]*b.a[0]}};}
static double dot(V a,V b){return a.a[0]*b.a[0]+a.a[1]*b.a[1]+a.a[2]*b.a[2];}
static bool cuts(const T &a,const T &b){
 auto q=sub(b.p[1],b.p[0]),r=sub(b.p[2],b.p[0]);
 for(int i=0;i<3;i++){auto s=sub(a.p[i],b.p[0]),d=sub(a.p[(i+1)%3],a.p[i]),h=cross(d,r);double det=dot(q,h);
 if(std::abs(det)<1e-12)continue;double u=dot(s,h)/det;if(u<=1e-5||u>=1-1e-5)continue;
 auto w=cross(s,q);double v=dot(d,w)/det,t=dot(r,w)/det;if(v>1e-5&&u+v<1-1e-5&&t>1e-5&&t<1-1e-5)return true;
 }return false;
}
struct B{double lo[3]={1e30,1e30,1e30},hi[3]={-1e30,-1e30,-1e30};void add(const B&b){for(int k=0;k<3;k++){lo[k]=std::min(lo[k],b.lo[k]);hi[k]=std::max(hi[k],b.hi[k]);}}bool hits(const B&b)const{return lo[0]<b.hi[0]&&hi[0]>b.lo[0]&&lo[1]<b.hi[1]&&hi[1]>b.lo[1]&&lo[2]<b.hi[2]&&hi[2]>b.lo[2];}};
static B box(const T&t){B b;for(int i=0;i<3;i++)for(int k=0;k<3;k++){b.lo[k]=std::min(b.lo[k],t.p[i].a[k]);b.hi[k]=std::max(b.hi[k],t.p[i].a[k]);}return b;}
struct Node{B b;int l=-1,r=-1,start,end;};
struct S{const T*tris;std::vector<B>b;std::vector<int>idx;std::vector<Node>n;
 int make(int i,int j){int z=n.size();n.emplace_back();Node o;o.start=i;o.end=j;for(int k=i;k<j;k++)o.b.add(b[idx[k]]);
 if(j-i>8){int a=0;for(int k=1;k<3;k++)if(o.b.hi[k]-o.b.lo[k]>o.b.hi[a]-o.b.lo[a])a=k;
 int mid=(i+j)/2;std::nth_element(idx.begin()+i,idx.begin()+mid,idx.begin()+j,[&](int x,int y){return b[x].lo[a]+b[x].hi[a]<b[y].lo[a]+b[y].hi[a];});o.l=make(i,mid);o.r=make(mid,j);}
 n[z]=o;return z;}
 int visit(int z,const B&b0,const T&a){const auto&o=n[z];if(!o.b.hits(b0))return 0;if(o.l>=0)return visit(o.l,b0,a)+visit(o.r,b0,a);int c=0;for(int h=o.start;h<o.end;h++){int i=idx[h];if(b0.hits(b[i])&&(cuts(a,tris[i])||cuts(tris[i],a)))c++;}return c;}
};
extern "C" int pairs(const T*a,int na,const T*b,int nb){if(!na||!nb)return 0;S s;s.tris=b;s.n.reserve(nb/3);s.idx.reserve(nb);s.b.reserve(nb);for(int i=0;i<nb;i++){s.idx.push_back(i);s.b.push_back(box(b[i]));}s.make(0,nb);int c=0;for(int i=0;i<na;i++)c+=s.visit(0,box(a[i]),a[i]);return c;}

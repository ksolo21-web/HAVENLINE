// Conservative double-precision AABB proposals for triangle narrow-phase.
// Bounds are [minx,miny,minz,maxx,maxy,maxz]; no geometric overlap predicate is
// used here, so coplanar/duplicate triangles cannot be silently discarded.
#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <numeric>
#include <vector>

namespace {
struct Node {
    std::array<double, 6> box;
    int begin, end, left = -1, right = -1;
};
struct Tree {
    const double* bounds;
    std::vector<int> order;
    std::vector<Node> nodes;
    Tree(const double* b, int n):bounds(b),order(n) {
        std::iota(order.begin(),order.end(),0);
        nodes.reserve(n*2);
        if (n) build(0,n);
    }
    int build(int start,int end) {
        Node node; node.begin=start;node.end=end;
        std::copy(bounds+order[start]*6,bounds+order[start]*6+6,node.box.begin());
        for(int k=start+1;k<end;k++) {
            const double* b=bounds+order[k]*6;
            for(int d=0;d<3;d++) {
                node.box[d]=std::min(node.box[d],b[d]);
                node.box[d+3]=std::max(node.box[d+3],b[d+3]);
            }
        }
        int id=nodes.size();nodes.push_back(node);
        if(end-start<=8)return id;
        int axis=0;
        for(int d=1;d<3;d++)if(node.box[d+3]-node.box[d]>node.box[axis+3]-node.box[axis])axis=d;
        int middle=(start+end)/2;
        std::nth_element(order.begin()+start,order.begin()+middle,order.begin()+end,[&](int a,int b){
            double ca=bounds[a*6+axis]+bounds[a*6+axis+3];
            double cb=bounds[b*6+axis]+bounds[b*6+axis+3];
            return ca==cb?a<b:ca<cb;
        });
        int left=build(start,middle),right=build(middle,end);
        nodes[id].left=left;nodes[id].right=right;
        return id;
    }
    static bool overlaps(const double* a,const double* b,double eps) {
        for(int d=0;d<3;d++)if(a[d]>b[d+3]+eps||b[d]>a[d+3]+eps)return false;
        return true;
    }
    void query(int id,int face,const uint8_t* affected,double eps,std::vector<int32_t>& pairs) const {
        const Node& node=nodes[id];const double* a=bounds+face*6;
        if(!overlaps(a,node.box.data(),eps))return;
        if(node.left>=0) {
            query(node.left,face,affected,eps,pairs);
            query(node.right,face,affected,eps,pairs);
        } else for(int k=node.begin;k<node.end;k++) {
            int other=order[k];
            if(other==face||(affected[other]&&other<face))continue;
            if(overlaps(a,bounds+other*6,eps)) {
                pairs.push_back(std::min(face,other));
                pairs.push_back(std::max(face,other));
            }
        }
    }
};
}

extern "C" int64_t aabb_pairs(const double* bounds,int32_t n,const uint8_t* affected,double eps,int32_t** output) {
    *output=nullptr;
    try {
        Tree tree(bounds,n);std::vector<int32_t> pairs;
        pairs.reserve(n*16);
        for(int i=0;i<n;i++)if(affected[i])tree.query(0,i,affected,eps,pairs);
        if(!pairs.empty()) {
            *output=static_cast<int32_t*>(std::malloc(pairs.size()*sizeof(int32_t)));
            if(!*output)return -1;
            std::memcpy(*output,pairs.data(),pairs.size()*sizeof(int32_t));
        }
        return pairs.size()/2;
    } catch(...) {return -1;}
}
extern "C" void aabb_free(void* data) {std::free(data);}

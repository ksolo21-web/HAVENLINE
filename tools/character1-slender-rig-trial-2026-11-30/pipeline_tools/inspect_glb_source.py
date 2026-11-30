#!/usr/bin/env python3
"""Read-only GLB identity/geometry inspection. Bone names are not anatomy proof."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
import struct
import numpy as np


def sha(data):return hashlib.sha256(data).hexdigest()


class SourceGLB:
    def __init__(self,path):
        self.path=Path(path);self.bytes=self.path.read_bytes()
        magic,version,length=struct.unpack_from('<III',self.bytes)
        assert magic==0x46546C67 and version==2 and length==len(self.bytes)
        at=12;self.binary=None;self.cache={}
        while at<len(self.bytes):
            size,kind=struct.unpack_from('<II',self.bytes,at);chunk=self.bytes[at+8:at+8+size];at+=8+size
            if kind==0x4E4F534A:self.j=json.loads(chunk)
            elif kind==0x004E4942:self.binary=chunk
        assert self.binary is not None

    def acc(self,index):
        if index in self.cache:return self.cache[index]
        a=self.j['accessors'][index]
        assert 'sparse' not in a,'Sparse accessors require a dedicated decoder; do not infer missing geometry.'
        view=self.j['bufferViews'][a['bufferView']];assert view.get('buffer',0)==0
        dtype=np.dtype({5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']])
        width={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT2':4,'MAT3':9,'MAT4':16}[a['type']]
        offset=view.get('byteOffset',0)+a.get('byteOffset',0)
        stride=view.get('byteStride',dtype.itemsize*width)
        values=np.ndarray((a['count'],width),dtype=dtype,buffer=self.binary,offset=offset,strides=(stride,dtype.itemsize)).copy()
        if a.get('normalized') and np.issubdtype(dtype,np.integer):values=np.maximum(values.astype(float)/np.iinfo(dtype).max,-1)
        self.cache[index]=values;return values

    def globals(self):
        local=[]
        for n in self.j['nodes']:
            if 'matrix' in n:m=np.array(n['matrix'],float).reshape(4,4).T
            else:
                x,y,z,w=n.get('rotation',[0,0,0,1]);q=np.array([x,y,z,w]);q=q/np.linalg.norm(q);x,y,z,w=q
                r=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
                m=np.eye(4);m[:3,:3]=r@np.diag(n.get('scale',[1,1,1]));m[:3,3]=n.get('translation',[0,0,0])
            local.append(m)
        parent={c:i for i,n in enumerate(self.j['nodes']) for c in n.get('children',[])};world=[None]*len(local)
        def calc(i):
            if world[i] is None:world[i]=calc(parent[i])@local[i] if i in parent else local[i]
            return world[i]
        for i in range(len(local)):calc(i)
        return np.array(world)

    def scene_vertices(self):
        world=self.globals();visible=set()
        def visit(i):
            visible.add(i)
            for c in self.j['nodes'][i].get('children',[]):visit(c)
        for root in self.j['scenes'][self.j.get('scene',0)]['nodes']:visit(root)
        rows=[];all_positions=[]
        for ni,n in enumerate(self.j['nodes']):
            if ni not in visible or 'mesh' not in n:continue
            for pi,p in enumerate(self.j['meshes'][n['mesh']]['primitives']):
                assert not any(k in p.get('extensions',{}) for k in ['KHR_draco_mesh_compression']),'Compressed geometry needs an actual decoder before anatomy checks.'
                attrs=p['attributes'];pos=self.acc(attrs['POSITION']).astype(float)
                if 'skin' in n:
                    skin=self.j['skins'][n['skin']]
                    ibm=self.acc(skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1) if 'inverseBindMatrices' in skin else np.repeat(np.eye(4)[None],len(skin['joints']),axis=0)
                    matrices=world[skin['joints']]@ibm
                    blended=np.zeros((len(pos),4,4))
                    for suffix in ['0','1']:
                        if 'JOINTS_'+suffix in attrs:
                            joints=self.acc(attrs['JOINTS_'+suffix]).astype(int);weights=self.acc(attrs['WEIGHTS_'+suffix])
                            blended+=np.einsum('vk,vkij->vij',weights,matrices[joints])
                    posed=np.einsum('vij,vj->vi',blended[:,:3,:3],pos)+blended[:,:3,3]
                else:posed=pos@world[ni,:3,:3].T+world[ni,:3,3]
                assert np.isfinite(posed).all()
                indices=self.acc(p['indices']).reshape(-1) if 'indices' in p else np.arange(len(pos))
                assert indices.min()>=0 and indices.max()<len(pos)
                referenced=np.unique(indices)
                if p.get('mode',4)==4:assert len(indices)%3==0
                visible_positions=posed[referenced]
                rows.append({'node':ni,'node_name':n.get('name'),'mesh':n['mesh'],'primitive':pi,'mode':p.get('mode',4),'vertices':len(pos),'index_count':len(indices),'triangles':len(indices)//3 if p.get('mode',4)==4 else None,'referenced_vertices':len(referenced),'attributes':sorted(attrs),'position_bytes_sha256':sha(self.acc(attrs['POSITION']).tobytes()),'world_bounds':[visible_positions.min(0).tolist(),visible_positions.max(0).tolist()]})
                all_positions.append(visible_positions)
        return rows,np.concatenate(all_positions)


def main():
    ap=argparse.ArgumentParser();ap.add_argument('model',type=Path);ap.add_argument('out',type=Path);ap.add_argument('--expected-sha256');args=ap.parse_args()
    m=SourceGLB(args.model);original=sha(m.bytes)
    if args.expected_sha256:assert original==args.expected_sha256
    rows,vertices=m.scene_vertices();lo,hi=vertices.min(0),vertices.max(0)
    skin_nodes=set(j for s in m.j.get('skins',[]) for j in s['joints'])
    anatomy=[{'node':i,'name':n.get('name'),'is_skin_joint':i in skin_nodes} for i,n in enumerate(m.j['nodes']) if re.search(r'hand|finger|thumb|index|middle|ring|pinky|little|knee|calf|shin|thigh|leg',n.get('name',''),re.I)]
    images=[]
    for i,image in enumerate(m.j.get('images',[])):
        payload=None
        if 'bufferView' in image:
            v=m.j['bufferViews'][image['bufferView']];start=v.get('byteOffset',0);payload=m.binary[start:start+v['byteLength']]
        elif image.get('uri','').startswith('data:'):payload=base64.b64decode(image['uri'].split(',',1)[1])
        images.append({'index':i,'name':image.get('name'),'mime_type':image.get('mimeType'),'embedded_sha256':sha(payload) if payload is not None else None,'external_uri':image.get('uri') if payload is None else None})
    report={'source_path':str(args.model.resolve()),'source_sha256':original,'file_bytes':len(m.bytes),'asset':m.j.get('asset'),'extensions_used':m.j.get('extensionsUsed',[]),'scene_geometry':rows,'total_accessor_vertices_including_instances':sum(r['vertices'] for r in rows),'total_referenced_vertices_including_instances':sum(r['referenced_vertices'] for r in rows),'total_triangles':sum(r['triangles'] or 0 for r in rows),'world_bounds':[lo.tolist(),hi.tolist()],'world_dimensions_xyz':(hi-lo).tolist(),'height_y_over_full_width_x':float((hi[1]-lo[1])/(hi[0]-lo[0])),'skins':[{'name':s.get('name'),'joint_count':len(s['joints'])} for s in m.j.get('skins',[])],'anatomical_node_names':anatomy,'animations':[{'name':a.get('name'),'channels':len(a['channels'])} for a in m.j.get('animations',[])],'embedded_images':images,'anatomy_status':'UNCONFIRMED until actual full-body and finger/knee closeup renders are inspected. Bone names alone do not prove modeled fingers or knees.','no_source_edits':sha(args.model.read_bytes())==original}
    args.out.mkdir(parents=True,exist_ok=True);(args.out/'geometry-identity.json').write_text(json.dumps(report,indent=2)+'\n')
    np.savez_compressed(args.out/'world_positions_for_view_planning.npz',positions=vertices)
    print(json.dumps({'sha256':original,'triangles':report['total_triangles'],'vertices':report['total_accessor_vertices_including_instances'],'dimensions_xyz':report['world_dimensions_xyz'],'skins':report['skins'],'anatomical_names':[x['name'] for x in anatomy],'report':str(args.out/'geometry-identity.json')}))


if __name__=='__main__':main()

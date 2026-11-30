#!/usr/bin/env python3
"""Read-only independent component review of the root-authored MCP proposal.

Reconstruct the packed named skin, compare frozen builder arrays, rescan whole
hands against the entire mesh, and capture identical exposed old/new views.
This does not export a model or approve any complete animation or character.
"""
from pathlib import Path
from types import SimpleNamespace
import hashlib
import json
import os
import sys
import numpy as np
from scipy.spatial.transform import Rotation, Slerp

ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT/'pipeline_tools/deps'),str(ROOT/'pipeline_tools'),str(ROOT/'local_rig')]
from render_glb import GLB,render,sheet
from offline_transition_mixer import OfflineMixer
import triangle_collision as C
from fit_digit_longitudinal import finite_face_normal_witness

BASE=ROOT/'evidence/rig_v05/functional_thumb_opposition'
NEW=BASE/'finger_mcp_volume/v03_exact_packing'
OLD=BASE/'finger_pip_volume/v02/half_angle'
OUT=ROOT/'critic_evidence/rig_v05/mcp_web_v03_component_review'
SOURCE=ROOT/'local_rig/character1-slender-rig-v05.glb'
REST=ROOT/'local_rig/repaired_rig_v03_correctives/rig.json'
FIST=BASE/'relaxed_fist_exposed_surface/both_hands_virtual_endpoint.npz'
VISIBILITY=ROOT/'critic_evidence/rig_v05/root_web_review/exposed-root-web-visibility.json'


def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def write(path,data):Path(path).write_text(json.dumps(data,indent=2,allow_nan=False)+'\n')


class ReconstructedSkin:
    def __init__(self,model,weights,contract):
        self.model=model
        with np.load(weights)as z:
            self.j=z['joints'].astype(np.int64);self.w=z['weights'].copy();self.names=z['joint_names'].tolist();self.mask=z['accessor_row_mask'].copy()
            assert np.array_equal(z['selected_positions'],model.pos[self.mask])
            assert np.array_equal(z['selected_rows'],np.flatnonzero(self.mask))
        self.ids={n:i for i,n in enumerate(self.names)}
        self.nodes={n['name']:i for i,n in enumerate(model.j['nodes'])if'name'in n}
        original=[model.j['nodes'][i]['name']for i in model.skin['joints']]
        assert self.names[:len(original)]==original
        self.contract=json.loads(Path(contract).read_text())
        rest={x['name']:np.asarray(x['rest_translation'])for x in json.loads(REST.read_text())['joints']}
        self.ibm=np.zeros((len(self.names),4,4));self.ibm[:len(original)]=model.ibm
        for a in self.contract['added_joints']:
            tr=next(t for t in self.contract['transforms']if t['target']==a['name'])
            p=np.asarray(a['rest_translation']);assert np.linalg.norm(p-rest[tr['anchor']])<1e-10
            assert a['rest_rotation']==[0,0,0,1]and a['rest_scale']==[1,1,1]
            ib=np.eye(4);ib[:3,3]=-p;self.ibm[self.ids[a['name']]]=ib
        assert (self.w>0).sum(1).max()<=4

    def evaluate(self,world):
        m=np.empty((len(self.names),4,4));count=len(self.model.skin['joints'])
        m[:count]=world[self.model.skin['joints']]@self.model.ibm
        for tr in self.contract['transforms']:
            first,last,anchor=[self.nodes[tr[k]]for k in ['first','last','anchor']]
            rotations=Rotation.from_matrix(np.stack([world[first,:3,:3],world[last,:3,:3]]))
            h=np.eye(4);h[:3,:3]=Slerp([0.,1.],rotations)([tr['fraction']]).as_matrix()[0]
            h[:3,3]=world[anchor,:3,3];i=self.ids[tr['target']];m[i]=h@self.ibm[i]
        b=np.einsum('vk,vkij->vij',self.w,m[self.j])
        p=np.einsum('vij,vj->vi',b[:,:3,:3],self.model.pos)+b[:,:3,3]
        n=np.einsum('vij,vj->vi',b[:,:3,:3],self.model.norm);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-20)
        return p,n

    def column(self,name):return np.where(self.j==self.ids[name],self.w,0).sum(1,dtype=np.float64)


def finite_pair(p,faces,pair):
    a,b=p[faces[pair]]
    context={'a_to_b':finite_face_normal_witness(a,b),'b_to_a':finite_face_normal_witness(b,a)}
    levels=[]
    for v in context.values():
        if v.get('finite_projection_overlap'):
            lo=v['minimum']['signed_normal_distance_m'];hi=v['maximum']['signed_normal_distance_m']
            levels.append(min(-lo,hi)if lo<0<hi else 0.)
    context['maximum_minority_side_excursion_m']=max(levels,default=0.)
    return context


def main():
    OUT.mkdir(parents=True,exist_ok=True)
    if(OUT/'numeric-report.json').exists():raise FileExistsError(OUT/'numeric-report.json')
    files=[SOURCE,REST,FIST,VISIBILITY,OLD/'hand_weights_overlay.npz',OLD/'helper_contract.json',NEW/'diagnostic_weights.npz',NEW/'diagnostic_helpers.json',NEW/'report.json']
    hashes={str(p.relative_to(ROOT)):sha(p)for p in files}
    model=GLB(SOURCE);mixer=OfflineMixer(model)
    old=ReconstructedSkin(model,OLD/'hand_weights_overlay.npz',OLD/'helper_contract.json')
    new=ReconstructedSkin(model,NEW/'diagnostic_weights.npz',NEW/'diagnostic_helpers.json')
    assert np.array_equal(old.mask,new.mask)
    hand_faces=new.mask[model.faces].any(1)
    outside=~new.mask
    thumb_names=[n for n in old.names if n.startswith('Thumb')]
    thumb_errors={n:float(np.max(np.abs(old.column(n)-new.column(n))))for n in thumb_names}
    proofs={'handRows':int(new.mask.sum()),'oldJointCount':len(old.names),'newJointCount':len(new.names),
            'outsideHandPackedEntriesExact':bool(np.array_equal(old.j[outside],new.j[outside])and np.array_equal(old.w[outside],new.w[outside])),
            'thumbColumnsMaximumDifference':thumb_errors,'maximumPositiveInfluences':int((new.w>0).sum(1).max()),
            'maximumWeightRowSumError':float(np.abs(new.w.sum(1,dtype=np.float64)-1).max())}
    visibility=json.loads(VISIBILITY.read_text());views={r['chain']:r for r in visibility['records']}
    os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
    cases=[('Index.L',.5,[180177,184302]),('Middle.L',1.1,[179881,184516]),('Middle.R',4.1,[182028,184940]),('Ring.R',4.7,[182204,185159]),('functional_thumb_over_fist',None,None)]
    reports=[];captures=[]
    for chain,t,pair in cases:
        label=f'FingerProbe-{t:.6f}'if t is not None else chain
        if t is None:
            with np.load(FIST)as z:world=z['global_matrices'].copy()
        else:_,world=mixer.matrices(*mixer.sample_local('FingerProbe',t))
        states={'before_pip_v02':old.evaluate(world),'after_mcp_v03':new.evaluate(world)}
        posepath=NEW/label/'half_angle.npz';files.append(posepath);hashes[str(posepath.relative_to(ROOT))]=sha(posepath)
        with np.load(posepath)as z:
            residual=float(np.linalg.norm(states['after_mcp_v03'][0]-z['positions'],axis=1).max())
            norm_residual=float(np.linalg.norm(states['after_mcp_v03'][1]-z['normals'],axis=1).max())
        assert residual<1e-12 and norm_residual<1e-12
        row={'case':label,'chain':chain,'timeS':t,'witnessPair':pair,'independentPositionResidualM':residual,'independentNormalResidual':norm_residual,'states':{}}
        for state,(p,n)in states.items():
            events,stats=C.scan(p,model.faces,hand_faces);ev=list(events.values())
            contexts=[{'pair':[e['face_a'],e['face_b']],**finite_pair(p,model.faces,[e['face_a'],e['face_b']])}for e in ev]
            item={'eventCount':len(ev),'events':ev,'statistics':stats,'finiteContexts':contexts,
                  'maximumFiniteMinoritySideExcursionM':max((x['maximum_minority_side_excursion_m']for x in contexts),default=0.)}
            if pair is not None:
                wit,_=C.narrow(p,model.faces,np.asarray([pair]),hand_faces)
                item['priorWitness']={'intersects':bool(wit),'event':next(iter(wit.values()))if wit else None,'finiteContext':finite_pair(p,model.faces,pair)}
            if state=='after_mcp_v03':
                ep=NEW/label/'half_angle-report.json';files.append(ep);hashes[str(ep.relative_to(ROOT))]=sha(ep)
                expected=json.loads(ep.read_text())['events'];item['builderEventIdsExactlyReproduced']=set(events)=={(e['face_a'],e['face_b'])for e in expected};assert item['builderEventIdsExactlyReproduced']
            row['states'][state]=item
            print(json.dumps({'case':label,'state':state,'events':len(ev),'maximumFiniteMinorityMm':item['maximumFiniteMinoritySideExcursionM']*1000}),flush=True)
        folder=OUT/label;folder.mkdir(exist_ok=True);images=[]
        if pair is not None:
            v=views[chain];center=np.asarray(v['samples_m'])[-1]
            selected=v['chosen_views']
            # Diagnostic color is used only in a transient actual-geometry proxy.
            ff=np.arange(model.faces.size,dtype=np.uint32).reshape(-1,3);uv=np.full((model.faces.size,2),.5,np.float32)
            uv[pair[0]*3:pair[0]*3+3,0]=.125;uv[pair[1]*3:pair[1]*3+3,0]=.875
            tex=np.full((4,12,3),180,np.uint8);tex[:,:4]=[45,210,225];tex[:,8:]=[240,75,60]
            for state,(p,n)in states.items():
                for i,view in enumerate(selected):
                    for diagnostic in [False,True]:
                        material='diagnostic'if diagnostic else'textured';path=folder/f'{state}-exposed-{i}-{material}.png'
                        pp=p[model.faces].reshape(-1,3)if diagnostic else p;nn=n[model.faces].reshape(-1,3)if diagnostic else n
                        proxy=SimpleNamespace(path=model.path,faces=ff if diagnostic else model.faces,uv=uv if diagnostic else model.uv,tex=tex if diagnostic else model.tex,pose=lambda *a,p=pp,n=nn,**k:(p,n))
                        render(proxy,path,angle=view['angle'],elevation=view['elevation'],center=center,span=.018,size=(1000,1000),caption=f'{chain} | {state} | {material} | {view["angle"]}/{view["elevation"]}')
                        images.append(path);captures.append({'path':str(path.relative_to(ROOT)),'sha256':sha(path),'case':label,'state':state,'material':material,'camera':{'angle':view['angle'],'elevation':view['elevation'],'center':center.tolist(),'span':.018}})
            sheet(images,folder/'exposed-before-after.jpg',columns=4,thumb=(500,500))
        # Whole-hand context for isolated curls, and both hands for the fist.
        sides=['L','R']if pair is None else[chain[-1]];whole=[]
        for side in sides:
            sign=1 if side=='L'else-1
            for state,(p,n)in states.items():
                proxy=SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,pose=lambda *a,p=p,n=n,**k:(p,n))
                for title,angle,el in [('palmar',0,-65),('oblique',sign*35,-20),('dorsal',0,65)]:
                    path=folder/f'{side}-{state}-{title}.png';center=np.array([sign*.744,.423,-.025])
                    render(proxy,path,angle=angle,elevation=el,center=center,span=.255,size=(1000,1000),caption=f'{chain} | {side} {state} | {title}')
                    whole.append(path);captures.append({'path':str(path.relative_to(ROOT)),'sha256':sha(path),'case':label,'state':state,'material':'textured','camera':{'angle':angle,'elevation':el,'center':center.tolist(),'span':.255}})
        sheet(whole,folder/'whole-hand-before-after.jpg',columns=3,thumb=(500,500))
        reports.append(row);write(OUT/'numeric-report.partial.json',{'proofs':proofs,'cases':reports})
    contact=[]
    definition=json.loads((BASE/'pip_v02_contact_retest/report.json').read_text())
    # Keep original endpoint definitions and selected triangle IDs unchanged.
    for case in ['index','grip']:
        if case=='grip':
            with np.load(FIST)as z:world=z['global_matrices'].copy()
        else:
            with np.load(BASE/'endpoints_v02/L_index/virtual_endpoint.npz')as z:tr,q,sc=[z[k].copy()for k in ['translation','rotation','scale']]
            ids=[new.nodes[f'{d}{k}.R']for d in ['Thumb','Index','Middle','Ring','Little']for k in [1,2,3]]
            with np.load(BASE/'endpoints_v02/R_index/virtual_endpoint.npz')as z:
                for a,k in [(tr,'translation'),(q,'rotation'),(sc,'scale')]:a[ids]=z[k][ids]
            _,world=mixer.matrices(tr,q,sc)
        before,_=old.evaluate(world);after,_=new.evaluate(world)
        for side in ['L','R']:
            entry=next(x for x in definition['cases']if x['case']==case and x['side']==side);ids=model.faces[entry['selectedFaceIds']]
            c0,c1=before[ids].mean(1),after[ids].mean(1)
            contact.append({'case':case,'side':side,'selectedFaceIds':entry['selectedFaceIds'],'maximumPatchVertexMovementM':float(np.linalg.norm(after[ids]-before[ids],axis=2).max()),'beforePadGapM':float(np.linalg.norm(c0[1]-c0[0])),'afterPadGapM':float(np.linalg.norm(c1[1]-c1[0]))})
    assert hashes=={str(p.relative_to(ROOT)):sha(p)for p in files}
    report={'status':'INDEPENDENT_COMPONENT_NUMERICS_COMPLETE_VISUAL_DISPOSITION_PENDING','scope':'Four exposed isolated MCP root-web witnesses and the frozen functional full-fist endpoint only. No animation-cycle, final-GLB, complete-hand or character approval.','inputSha256':hashes,'reviewerCodeSha256':sha(__file__),'rendererSha256':sha(ROOT/'pipeline_tools/deps/render_glb.py'),'proofs':proofs,'cases':reports,'functionalContactPatchComparison':contact,'captures':captures,'inputHashesUnchanged':True,'metricMeaning':'Finite opposing-plane minority-side range is local geometric context, not volumetric penetration depth. Every detected event is retained.'}
    write(OUT/'numeric-report.json',report);print(OUT/'numeric-report.json',flush=True)


if __name__=='__main__':main()

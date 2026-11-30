#!/usr/bin/env python3
"""Retest the failed coherent Little endpoint with current sampled supports."""
import json
import numpy as np
from fit_thumb_motion import ROOT,Trial,C,sha
from test_functional_thumb_paths import NamedHandSkin
from classify_thumb_trial_contacts import Context
from fit_digit_longitudinal import finite_face_normal_witness


def main():
    root=ROOT/'evidence/rig_v05/functional_thumb_opposition';out=root/'little_supported_endpoint_screen';out.mkdir(exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';branch=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz';semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    weights=root/'index_dip_sampled_support/samples_3/hand_weights_overlay.npz';contract=weights.parent/'helper_contract.json'
    trial=Trial(candidate,branch,semantics);skin=NamedHandSkin(trial,weights,contract);context=Context(trial);context.joint_names=skin.names
    trial.model.joints,trial.model.weights=skin.ji,skin.ww
    paths=[root/f'endpoints_v02/{side}_little/virtual_endpoint.npz'for side in ['L','R']]
    with np.load(paths[0])as z:tr,q,sc=[z[k].copy()for k in ['translation','rotation','scale']]
    ids=[trial.names[f'{d}{k}.R']for d in ['Thumb','Index','Middle','Ring','Little']for k in [1,2,3]]
    with np.load(paths[1])as z:
        for arr,key in zip([tr,q,sc],['translation','rotation','scale']):arr[ids]=z[key][ids]
    local,world=trial.mixer.matrices(tr,q,sc);p,n=skin.evaluate(world)
    events,stats=C.scan(p,trial.model.faces,trial.affected);es=list(events.values())
    thumb=np.array([n.startswith('Thumb')for n in skin.names]);mass=np.where(thumb[skin.ji],skin.ww,0).sum(1)
    major=mass[trial.model.faces].max(1)>.1;te=[e for e in es if major[[e['face_a'],e['face_b']]].any()]
    classified=[]
    for e in te:
        item=context.event(e,p);a,b=p[trial.model.faces[[e['face_a'],e['face_b']]]]
        item['finiteProjectionContext']={'a_to_b':finite_face_normal_witness(a,b),'b_to_a':finite_face_normal_witness(b,a)};classified.append(item)
    archive=out/'both_hands.npz';np.savez_compressed(archive,positions=p,normals=n,translation=tr,rotation=q,scale=sc,local=local,global_matrices=world)
    pads=[]
    for side in ['L','R']:
        prior=json.loads((root/f'endpoints_v02/{side}_little/report.json').read_text());faces=np.array(prior['selected']['selectedPatchFaces'])
        tri=p[trial.model.faces[faces]];centers=tri.mean(1);normal=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);normal/=np.linalg.norm(normal,axis=1,keepdims=True)
        pads.append({'side':side,'sourceFaces':faces.tolist(),'padGapM':float(np.linalg.norm(centers[0]-centers[1])),
            'targetOffsetErrorM':float(np.linalg.norm(centers[0]-centers[1]-.001*normal[1])), 'outwardNormalDot':float(normal[0]@normal[1])})
    files=[candidate,branch,semantics,weights,contract]+paths
    report={'status':'LITTLE_CONTACT_ENDPOINT_STILL_UNAPPROVED','inputSha256':{str(x.relative_to(ROOT)):sha(x)for x in files},'codeSha256':sha(__file__),
        'eventCount':len(es),'thumbMajorEventCount':len(te),'events':es,'thumbPhysicalContext':classified,'statistics':stats,'padGoals':pads,
        'interpretation':'This re-evaluates the best earlier bounded coherent Little fit. Failure is not a proof of global anatomical unreachability; no contact is claimed and no stronger pose is forced through the palm.',
        'archiveSha256':sha(archive),'handEdgeStrain':trial.strain(p)}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({'events':len(es),'thumbMajor':len(te),'pads':pads}),flush=True)


if __name__=='__main__':main()

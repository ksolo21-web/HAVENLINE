#!/usr/bin/env python3
"""Independent mechanical check of a combined payload; no rig quality score."""
from pathlib import Path
import hashlib,json
import numpy as np
from scipy.spatial.transform import Rotation

ROOT=Path(__file__).resolve().parents[1]
def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main():
    folder=ROOT/'evidence/combined_builder_setup/unapproved-helper-compatibility-fixture'
    overlay=ROOT/'evidence/rig_v05/functional_thumb_opposition/sampled_cmc/samples_5/hand_weights_overlay.npz'
    contract_path=overlay.parent/'helper_contract.json'
    inputs=[folder/'rig.json',folder/'weights.npz',folder/'animations.npz',overlay,contract_path]
    hashes={str(p.relative_to(ROOT)):sha(p)for p in inputs}
    rig=json.loads((folder/'rig.json').read_text());joint_names=[j['name']for j in rig['joints']]
    lookup={n:i for i,n in enumerate(joint_names)};count=len(joint_names)
    with np.load(overlay)as z:
        mask=z['accessor_row_mask'];src_names=z['joint_names'].tolist();src_ji=z['joints'][mask];src_w=z['weights'][mask]
    with np.load(folder/'weights.npz')as z:
        dst_ji=z['joints'][mask];dst_w=z['weights'][mask]
        assert z['joint_names'].tolist()==joint_names
    remap=np.array([lookup[n]for n in src_names]);src_dense=np.zeros((int(mask.sum()),count));dst_dense=np.zeros_like(src_dense)
    rows=np.arange(len(src_dense))[:,None]
    np.add.at(src_dense,(rows,remap[src_ji]),src_w);np.add.at(dst_dense,(rows,dst_ji),dst_w)
    ring=[lookup[f'Ring{k}.R']for k in [1,2,3]]
    other=sorted(set(range(count))-set(ring))
    unchanged=np.array_equal(src_dense[:,other],dst_dense[:,other])
    assert unchanged
    ring_error=float(np.max(np.abs(src_dense[:,ring].sum(1)-dst_dense[:,ring].sum(1))))
    rest=np.array([j['rest_translation']for j in rig['joints']],float)
    parents=[j.get('parent')for j in rig['joints']]
    local_rest=np.array([p if parent is None else p-rest[parent]for p,parent in zip(rest,parents)])
    contracts=json.loads(contract_path.read_text())['transforms'];records=[]
    with np.load(folder/'animations.npz')as archive:
        clip=next(c for c in rig['clips']if c['name']=='HandRanges');times=archive[clip['times_file']]
        for requested in [0.,2.7,5.75,6.85,8.4]:
            key=int(np.argmin(np.abs(times-requested)));q=np.tile([0.,0.,0.,1.],(count,1));t=local_rest.copy();s=np.ones((count,3))
            for channel in clip['channels']:
                value=archive[channel['values_file']][key]
                target={'rotation':q,'translation':t,'scale':s}[channel['path']]
                target[channel['joint']]=value
            local=np.tile(np.eye(4),(count,1,1));local[:,:3,:3]=Rotation.from_quat(q).as_matrix()*s[:,None,:];local[:,:3,3]=t
            worlds={}
            def visit(i):
                if i not in worlds:worlds[i]=local[i]if parents[i]is None else visit(parents[i])@local[i]
                return worlds[i]
            world=np.array([visit(i)for i in range(count)])
            for item in contracts:
                first,last,anchor,target=[lookup[item[k]]for k in ['first','last','anchor','target']]
                a=Rotation.from_matrix(world[first,:3,:3]);b=Rotation.from_matrix(world[last,:3,:3])
                expected=a*Rotation.from_rotvec((a.inv()*b).as_rotvec()*item['fraction'])
                angular=float((expected.inv()*Rotation.from_matrix(world[target,:3,:3])).magnitude())
                position=float(np.linalg.norm(world[target,:3,3]-world[anchor,:3,3]))
                records.append({'requestedTime':requested,'actualStoredKeyTime':float(times[key]),'helper':item['target'],
                                'fraction':item['fraction'],'rotationErrorRadians':angular,'anchorPositionErrorM':position})
    checks={'allSelectedNonRingSkinColumnsExactAfterNameRemap':unchanged,
            'rightRingTotalPreservedWithinFloat32':ring_error<2e-7,
            'allThirtyStoredHelperRotationsWithin1eMinus6Radians':all(r['rotationErrorRadians']<1e-6 for r in records),
            'allHelperAnchorsWithin1eMinus9Meters':all(r['anchorPositionErrorM']<1e-9 for r in records),
            'source82ToFixture84NameMappingUsed':len(src_names)==82 and count==84,
            'noExportOrSourceMutation':hashes=={str(p.relative_to(ROOT)):sha(p)for p in inputs}}
    report={'status':'MECHANICAL_PAYLOAD_CHECK_ONLY_NOT_CHARACTER_APPROVAL','inputSha256':hashes,'codeSha256':sha(__file__),
        'checks':checks,'pass':all(checks.values()),'selectedHandRows':int(mask.sum()),'rightRingTotalMaxError':ring_error,
        'sourceToFixtureHelperIndices':[{ 'name':n,'source':src_names.index(n),'fixture':lookup[n]}for n in src_names if n.startswith('ThumbCMC')],
        'storedKeyTransformChecks':records,'limits':'No GLB export, interpolation-between-key test, deformation clearance, pose or motion quality approval. This independently verifies actual fixture name remapping and stored fractional CMC transforms.'}
    path=ROOT/'evidence/combined_builder_setup/independent_cmc_probe.json'
    path.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({'checks':checks,'maxAngularError':max(r['rotationErrorRadians']for r in records),'maxPositionError':max(r['anchorPositionErrorM']for r in records),'sha256':sha(path)}))
    assert report['pass'],checks


if __name__=='__main__':main()

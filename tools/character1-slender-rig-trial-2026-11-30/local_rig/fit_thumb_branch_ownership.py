#!/usr/bin/env python3
"""Replace only the thumb hard-core definition with a measured real branch.

The four-finger cores, hand domains and wrist boundary are preserved. The
continuous ten-owner graph field is solved again under the new boundary.
No source or frozen map is modified; no fixed-Z thumb classifier is used.
"""
from pathlib import Path
import json,sys
import numpy as np
from scipy.sparse import coo_matrix,diags
from scipy.sparse.linalg import splu
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools'))
from fit_thumb_motion import sha,smooth


def main():
    base_path=ROOT/'evidence/hand_weights/v02c/ownership.npz'
    coordinates_path=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/branch-coordinate-proposal.npz'
    analysis_path=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/thumb-branch-analysis.json'
    mesh_path=ROOT/'local_rig/repaired_rig_v03_correctives/bind_mesh.npz'
    landmarks_path=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
    out=ROOT/'evidence/hand_weights/thumb_branch_v02d';out.mkdir(parents=True,exist_ok=True)
    if(out/'ownership.npz').exists():raise FileExistsError(out/'ownership.npz')
    files=[base_path,coordinates_path,analysis_path,mesh_path,landmarks_path]
    hashes={str(p.relative_to(ROOT)):sha(p)for p in files}
    assert sha(base_path)=='26b1c0059082f2f29ffbcbc26e8f00133a9df45c21f8faa4f5beee093743dfae'
    with np.load(base_path)as z:base={k:z[k].copy()for k in z.files}
    with np.load(mesh_path)as z:tri=z['triangles'].copy();p=z['positions'].copy();inv=z['original_to_unique'].copy()
    assert np.array_equal(base['positions'],p)and np.array_equal(base['original_to_unique'],inv)
    with np.load(coordinates_path)as z:coordinates={k:z[k].copy()for k in z.files}
    n=len(p);owner=base['distal_owner'].copy();old_owner=owner.copy();domain_side=base['domain_side'].copy()
    owner[np.isin(owner,[4,9])]=-1
    branch_counts=[]
    for side,label in [('L',4),('R',9)]:
        rowmask=coordinates[f'{side}_shaft_component_rows']
        branch=np.zeros(n,bool);used=inv>=0;np.logical_or.at(branch,inv[used],rowmask[used])
        assert np.array_equal(branch[inv[used]],rowmask[used]),'A duplicate-position branch label differs'
        assert np.all((owner[branch]<0)|(owner[branch]==label)),'Measured thumb core conflicts with an existing four-finger core'
        owner[branch]=label
        branch_counts.append({'side':side,'oldCoreVertices':int((old_owner==label).sum()),'newCoreVertices':int(branch.sum()),
             'addedCoreVertices':int((branch&(old_owner!=label)).sum()),'removedOldCoreVertices':int(((old_owner==label)&~branch).sum())})
    edges=np.unique(np.sort(np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]]),axis=1),axis=0)
    raw=np.zeros((n,10));solve_report=[]
    for sign,offset in [(1,0),(-1,5)]:
        domain=domain_side==sign;rows=np.flatnonzero(domain);index=np.full(n,-1,np.int64);index[rows]=np.arange(len(rows))
        e=edges[domain[edges].all(1)];length=np.linalg.norm(p[e[:,0]].astype(float)-p[e[:,1]],axis=1)
        conductance=1/np.maximum(length,1e-5);a=index[e[:,0]];b=index[e[:,1]]
        graph=coo_matrix((np.r_[conductance,conductance],(np.r_[a,b],np.r_[b,a])),shape=(len(rows),len(rows))).tocsr()
        lap=diags(np.asarray(graph.sum(1)).ravel())-graph
        hard=owner[rows]>=0;wrist=(p[rows,0]*sign<=.655)&~hard;fixed=hard|wrist;free=~fixed
        prescribed=np.zeros((len(rows),5));prescribed[np.flatnonzero(hard),owner[rows[hard]]-offset]=1
        if free.any():prescribed[free]=splu(lap[free][:,free].tocsc()).solve(-lap[free][:,fixed]@prescribed[fixed])
        assert prescribed.min()>-1e-9 and prescribed.sum(1).max()<1+1e-9
        raw[rows,offset:offset+5]=np.clip(prescribed,0,1)
        solve_report.append({'sideSign':sign,'domainVertices':len(rows),'fixedVertices':int(fixed.sum()),
            'freeVertices':int(free.sum()),'maximumFreeLaplacianResidual':float(np.max(np.abs(lap[free]@prescribed)))})
    landmarks=json.loads(landmarks_path.read_text())['hands'];gates=np.zeros_like(raw)
    for sign,side,offset in [(1,'L',0),(-1,'R',5)]:
        domain=domain_side==sign
        gates[domain,offset:offset+4]=smooth((p[domain,0]*sign-.735)/.040)[:,None]
        thumb=landmarks[side]['digits']['thumb']['joints'];origin=np.array(thumb['CMC']['position'])
        axis=np.array(thumb['MCP']['position'])-origin;axis/=np.linalg.norm(axis)
        gates[domain,offset+4]=smooth((((p[domain]-origin)@axis)+.010)/.045)
    fractions=(raw*gates).astype(np.float32);activation=fractions.astype(float).sum(1).astype(np.float32)
    remaining=(1-fractions.astype(float).sum(1)).astype(np.float32)
    probabilities=np.divide(fractions,activation[:,None],out=np.zeros_like(fractions),where=activation[:,None]>1e-12)
    outside=domain_side==0
    # Preserve the original arrays byte-for-byte outside the declared field.
    fractions[outside]=base['digit_weights'][outside];activation[outside]=base['activation'][outside]
    remaining[outside]=base['remaining_hand_weight'][outside];probabilities[outside]=base['ownership_probabilities'][outside]
    names=base['digit_names'];hard=np.flatnonzero(owner>=0);foreign=fractions[hard].copy();foreign[np.arange(len(hard)),owner[hard]]=0
    four=np.isin(old_owner,[0,1,2,3,5,6,7,8]);thumb=np.isin(owner,[4,9])
    checks={'bindOrderExact':np.array_equal(base['positions'],p)and np.array_equal(base['original_to_unique'],inv),
        'fourFingerCoreLabelsExact':np.array_equal(owner[four],old_owner[four]),
        'fourFingerCoreFractionsExact':np.array_equal(fractions[four],base['digit_weights'][four]),
        'outsideFieldFractionsExact':np.array_equal(fractions[outside],base['digit_weights'][outside]),
        'outsideFieldRemainingExact':np.array_equal(remaining[outside],base['remaining_hand_weight'][outside]),
        'allHardCoresHaveZeroForeignDigitMass':bool(np.count_nonzero(foreign)==0),
        'allMeasuredThumbCoreActivationExactlyOne':bool(np.all(activation[thumb]==1)),
        'nonnegativeFractions':bool(np.all(fractions>=0)),'activationAtMostOne':bool(np.all(activation<=1)),
        'partitionWithinFloat32Tolerance':float(np.max(np.abs(fractions.astype(float).sum(1)+remaining-1)))<2e-7}
    np.savez_compressed(out/'ownership.npz',distal_owner=owner,digit_weights=fractions,ownership_probabilities=probabilities,
        activation=activation,remaining_hand_weight=remaining,hand_domain_mask=base['hand_domain_mask'],domain_side=domain_side,
        digit_names=names,original_to_unique=inv,positions=p,raw_harmonic_ownership=raw.astype(np.float32))
    delta=np.abs(fractions.astype(float)-base['digit_weights'].astype(float))
    report={'status':'NEW_TOPOLOGICAL_BOUNDARY_PROPOSAL_REQUIRES_ALL_HAND_RETESTS','codeSha256':sha(__file__),'inputSha256':hashes,
        'method':'Use the actual isolated distal-thumb connected component after the measured contour split plus0.5mm as the new thumb Dirichlet core. Preserve all four-finger cores, hand domains and wrist boundary; solve the same positive inverse-edge-length Laplace system. Preserve existing activation envelope policy.',
        'branchCoreCounts':branch_counts,'solves':solve_report,'checks':checks,'allChecksPass':all(checks.values()),
        'changedWeldedRows':int(np.count_nonzero(delta.max(1)>0)),'maximumDigitFractionChange':float(delta.max()),
        'ownershipSha256':sha(out/'ownership.npz'),'inputHashesUnchanged':hashes=={str(x.relative_to(ROOT)):sha(x)for x in files}}
    (out/'ownership-report.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report),flush=True)
    if not report['allChecksPass']or not report['inputHashesUnchanged']:raise ValueError('Boundary proof failed')


if __name__=='__main__':main()

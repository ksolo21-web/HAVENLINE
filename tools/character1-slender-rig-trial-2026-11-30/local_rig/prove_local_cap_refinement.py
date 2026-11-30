#!/usr/bin/env python3
"""Virtual conforming refinement of a declared hand patch, never a rig export.

Only seed triangles are recursively shortened. Every marked geometric edge is
split on both incident faces, preserving watertightness. New vertex attributes
and weights are interpolated from that edge. Original rows remain byte equal.
This tests whether coarse facets cause a specific fold; it is not approval.
"""
from pathlib import Path
from types import SimpleNamespace
import argparse, json, sys
import numpy as np
from fit_thumb_motion import ROOT, Trial, C, sha
sys.path.insert(0, str(ROOT/'pipeline_tools'))
from verify_repaired_hand_topology import topology


def refine(model, seeds, max_edge):
    base_n = len(model.pos)
    positions = [p.copy() for p in model.pos]
    normals = [n.copy() for n in model.norm]
    uv = [u.copy() for u in model.uv]
    joints = [j.copy() for j in model.joints]
    weights = [w.copy() for w in model.weights]
    faces = model.faces.copy()
    ancestors = np.arange(len(faces), dtype=np.int64)
    bary = np.repeat(np.eye(3)[None], len(faces), axis=0)
    row_provenance = []
    midpoint_rows = {}
    max_discard = 0.
    refinements = []

    for iteration in range(20):
        pp = np.asarray(positions)
        _, welded = np.unique(pp, axis=0, return_inverse=True)
        wf = welded[faces]
        target = np.isin(ancestors, seeds)
        marked = set()
        for face, weld in zip(faces[target], wf[target]):
            for e in range(3):
                a, b = int(face[e]), int(face[(e+1)%3])
                if np.linalg.norm(pp[a].astype(float)-pp[b].astype(float)) > max_edge:
                    marked.add(tuple(sorted((int(weld[e]), int(weld[(e+1)%3])))))
        if not marked: break
        new_faces, new_ancestors, new_bary = [], [], []
        split_count = 0
        for fi, (face, weld, parent, fb) in enumerate(zip(faces, wf, ancestors, bary)):
            mask = [tuple(sorted((int(weld[e]), int(weld[(e+1)%3])))) in marked for e in range(3)]
            if not any(mask):
                new_faces.append(face); new_ancestors.append(parent); new_bary.append(fb)
                continue
            split_count += 1
            mids = {}
            mb = {}
            for e in range(3):
                if not mask[e]: continue
                a, b = int(face[e]), int(face[(e+1)%3])
                key = tuple(sorted((a, b)))
                if key not in midpoint_rows:
                    row = len(positions)
                    p = ((positions[a].astype(float)+positions[b].astype(float))*.5).astype(np.float32)
                    n = normals[a].astype(float)+normals[b].astype(float)
                    n /= max(np.linalg.norm(n), 1e-20)
                    tex = ((uv[a].astype(float)+uv[b].astype(float))*.5).astype(np.float32)
                    dense = np.zeros(len(model.skin['joints']), float)
                    np.add.at(dense, joints[a], weights[a].astype(float)*.5)
                    np.add.at(dense, joints[b], weights[b].astype(float)*.5)
                    top = np.argsort(dense)[-4:][::-1]
                    kept = dense[top]
                    discard = float(dense.sum()-kept.sum())
                    max_discard = max(max_discard, discard)
                    # Normalize only newly authored rows, as a GLB skin requires.
                    kept = (kept/kept.sum()).astype(np.float32)
                    positions.append(p); normals.append(n.astype(np.float32)); uv.append(tex)
                    joints.append(top.astype(np.int64)); weights.append(kept)
                    row_provenance.append({'row': row, 'parentRows': [a, b], 'fraction': .5,
                                           'basisFace': int(parent), 'barycentric': ((fb[e]+fb[(e+1)%3])*.5).tolist()})
                    midpoint_rows[key] = row
                mids[e] = midpoint_rows[key]
                mb[e] = (fb[e]+fb[(e+1)%3])*.5
            count = sum(mask)
            if count == 1:
                e = mask.index(True)
                order = [e, (e+1)%3, (e+2)%3]
                a, b, c = [int(face[i]) for i in order]
                ba, bb, bc = [fb[i] for i in order]
                m, bm = mids[e], mb[e]
                children = [([a,m,c], [ba,bm,bc]), ([m,b,c], [bm,bb,bc])]
            elif count == 2:
                e = next(i for i in range(3) if mask[i] and mask[(i+1)%3])
                order = [e, (e+1)%3, (e+2)%3]
                a, b, c = [int(face[i]) for i in order]
                ba, bb, bc = [fb[i] for i in order]
                m, n = mids[e], mids[(e+1)%3]
                bm, bn = mb[e], mb[(e+1)%3]
                children = [([m,b,n], [bm,bb,bn]), ([a,m,n], [ba,bm,bn]), ([a,n,c], [ba,bn,bc])]
            else:
                a,b,c = map(int,face); ba,bb,bc = fb
                m,n,o = (mids[i] for i in range(3)); bm,bn,bo = (mb[i] for i in range(3))
                children = [([a,m,o], [ba,bm,bo]), ([m,b,n], [bm,bb,bn]),
                            ([o,n,c], [bo,bn,bc]), ([m,n,o], [bm,bn,bo])]
            for child, child_bary in children:
                new_faces.append(child); new_ancestors.append(parent); new_bary.append(child_bary)
        faces = np.asarray(new_faces, np.int64)
        ancestors = np.asarray(new_ancestors, np.int64)
        bary = np.asarray(new_bary, float)
        refinements.append({'iteration': iteration, 'markedGeometricEdges': len(marked),
                            'splitFaces': split_count, 'totalFaces': len(faces), 'totalRows': len(positions)})
        print(json.dumps(refinements[-1]), flush=True)
    else:
        raise ValueError('Refinement failed to converge')
    result = SimpleNamespace(pos=np.asarray(positions), norm=np.asarray(normals), uv=np.asarray(uv),
                             joints=np.asarray(joints), weights=np.asarray(weights), faces=faces)
    return result, ancestors, bary, row_provenance, refinements, max_discard


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--max-edge', type=float, default=.003)
    parser.add_argument('--seeds', type=int, nargs='+', default=[183271,185389])
    parser.add_argument('--out', type=Path, default=ROOT/'evidence/rig_v05/local_cap_refinement_proof')
    args = parser.parse_args()
    candidate = ROOT/'local_rig/character1-slender-rig-v05.glb'
    proposal = ROOT/'evidence/rig_v05/thumb_weight_fit/proposal-0.5-0.95-0.npz'
    semantics = ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    inputs = {str(x.relative_to(ROOT)): sha(x) for x in [candidate,proposal,semantics]}
    trial = Trial(candidate, proposal, semantics)
    base = trial.model
    refined, ancestor, bary, provenance, iterations, discard = refine(base, args.seeds, args.max_edge)
    counts = np.bincount(ancestor, minlength=len(base.faces))
    changed = counts != 1
    changed_faces = np.flatnonzero(changed)
    referenced_changed = np.unique(base.faces[changed])
    p = base.pos[referenced_changed]
    contained = ((np.abs(p[:,0])>=.63)&(np.abs(p[:,0])<=.89)&(p[:,1]>=.35)&(p[:,1]<=.51)&(p[:,2]>=-.13)&(p[:,2]<=.095)).all()
    predicted = np.einsum('fij,fjk->fik', bary, base.pos[base.faces[ancestor]].astype(float))
    position_error = np.linalg.norm(predicted-refined.pos[refined.faces], axis=2)
    predicted_uv = np.einsum('fij,fjk->fik', bary, base.uv[base.faces[ancestor]].astype(float))
    uv_error = np.linalg.norm(predicted_uv-refined.uv[refined.faces], axis=2)
    target_faces = refined.faces[np.isin(ancestor,args.seeds)]
    target_max = max(float(np.linalg.norm(refined.pos[target_faces[:,e]].astype(float)-refined.pos[target_faces[:,(e+1)%3]].astype(float),axis=1).max()) for e in range(3))
    before_top, after_top = topology(base), topology(refined)
    checks = {'originalRowsExact': all(np.array_equal(getattr(base,k),getattr(refined,k)[:len(base.pos)]) for k in ['pos','norm','uv','joints','weights']),
        'outsideChangedFaceRowsExact': np.array_equal(base.faces[~changed], refined.faces[~changed[ancestor]]),
        'changedOriginalTrianglesInsideDeclaredHands': bool(contained),
        'targetMaximumEdgeAtMostRequested': target_max<=args.max_edge,
        'topologyHasZeroDefects': all(after_top[k]==0 for k in ['boundaryEdges','nonManifoldEdges','twoFaceEdgesWithInconsistentOrientation','collapsedTriangles','duplicateGeometricTriangleExcess']),
        'eulerPreserved': before_top['eulerCharacteristic']==after_top['eulerCharacteristic'],
        'positionsWithinUnchanged2MicrometreProvenanceGate': float(position_error.max())<=2e-6,
        'uvWithinUnchanged2e6ProvenanceGate': float(uv_error.max())<=2e-6,
        'interpolatedWeightsNeedNoTruncationBeyond1e8': discard<=1e-8}
    args.out.mkdir(parents=True,exist_ok=True)
    np.savez_compressed(args.out/'virtual_refinement_arrays.npz', positions=refined.pos,normals=refined.norm,uvs=refined.uv,
        joints=refined.joints,weights=refined.weights,faces=refined.faces,ancestor_faces=ancestor,triangle_corner_barycentric=bary)
    (args.out/'new-row-provenance.json').write_text(json.dumps(provenance,indent=2)+'\n')
    report = {'status':'VIRTUAL_LOCAL_REFINEMENT_PROOF_NOT_APPROVED_OR_EXPORTED','inputSha256':inputs,'codeSha256':sha(__file__),
        'seeds':args.seeds,'requestedMaximumEdgeM':args.max_edge,'seedDescendantMaxEdgeM':target_max,
        'affectedOriginalFaceIds':changed_faces.tolist(),'newRows':len(refined.pos)-len(base.pos),'iterations':iterations,
        'maximumParentTrianglePositionResidualM':float(position_error.max()),'maximumParentTriangleUvResidual':float(uv_error.max()),
        'maximumDiscardedJointMass':discard,'beforeTopology':before_top,'afterTopology':after_top,'checks':checks,'poses':[]}
    for clip,t in [('HandRanges',0.),('FingerProbe',4.7),('HandRanges',2.7),('FingerProbe',7.1),('HandRanges',8.4)]:
        positions,_,_,worlds = trial.pose(clip,t,.4,.5,0.)
        mats = worlds[base.skin['joints']]@base.ibm
        start = len(base.pos)
        blend = np.einsum('vk,vkij->vij',refined.weights[start:],mats[refined.joints[start:]])
        appended = np.einsum('vij,vj->vi',blend[:,:3,:3],refined.pos[start:])+blend[:,:3,3]
        posed = np.vstack((positions,appended))
        old_events,old_stats=C.scan(positions,base.faces,changed)
        events,stats=C.scan(posed,refined.faces,changed[ancestor])
        new_events=[]
        for event in events.values():
            event=dict(event)
            event['basisFaceIds']=[int(ancestor[event['face_a']]),int(ancestor[event['face_b']])]
            new_events.append(event)
        record={'clip':clip,'time':t,'beforeEvents':list(old_events.values()),'beforeStatistics':old_stats,
                'afterEvents':new_events,'afterStatistics':stats,
                'eventsBetweenSeedDescendants':[e for e in new_events if set(e['basisFaceIds'])==set(args.seeds)]}
        report['poses'].append(record)
        print(json.dumps({'clip':clip,'time':t,'before':len(old_events),'after':len(events),'seedPairAfter':len(record['eventsBetweenSeedDescendants'])}),flush=True)
        (args.out/'report.partial.json').write_text(json.dumps(report,indent=2)+'\n')
    report['inputHashesUnchanged']=inputs=={str(x.relative_to(ROOT)):sha(x) for x in [candidate,proposal,semantics]}
    (args.out/'report.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__=='__main__':main()

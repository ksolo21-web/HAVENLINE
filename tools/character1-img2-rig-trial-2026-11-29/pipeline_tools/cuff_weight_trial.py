#!/usr/bin/env python3
"""Bounded boot-fleece experiment; preserve geometry and retain every source/candidate.

Only thigh influence in the original BootFleece semantic region is transferred to
the same-side shin, with a smooth confidence ramp. Lower-foot/toe weights and
all animation channels stay unchanged. This is a trial, never automatic approval.
"""
from __future__ import annotations
import argparse
from collections import defaultdict
import copy
import hashlib
import json
import math
from pathlib import Path
import struct

import numpy as np
import img2_adapter as adapter
from rig_skin_conditioning import SkinBinding, validate_binding

r = adapter.rigmod


def arrays(rig):
    primitive = rig._document["meshes"][0]["primitives"][0]
    values = {k: np.asarray(r.read_accessor(rig._document, rig._bin, a)) for k,a in primitive["attributes"].items()}
    values["indices"] = np.asarray(r.read_accessor(rig._document,rig._bin,primitive["indices"]), dtype=int).ravel()
    return values


def patch_weights(path, rig, j, w):
    doc = copy.deepcopy(rig._document)
    binary = bytearray(rig._bin)
    primitive = doc["meshes"][0]["primitives"][0]
    for semantic, values, ctype, kind in [("JOINTS_0",j,5123,"<u2"),("WEIGHTS_0",w,5126,"<f4")]:
        binary.extend(b"\0" * (-len(binary)%4))
        raw = np.asarray(values,dtype=kind).tobytes()
        offset = len(binary); binary.extend(raw)
        doc["bufferViews"].append({"buffer":0,"byteOffset":offset,"byteLength":len(raw),"target":34962})
        doc["accessors"].append({"bufferView":len(doc["bufferViews"])-1,"byteOffset":0,
            "componentType":ctype,"count":len(values),"type":"VEC4"})
        primitive["attributes"][semantic] = len(doc["accessors"])-1
    doc["buffers"][0]["byteLength"] = len(binary)
    jb = json.dumps(doc,separators=(",",":")).encode(); jb += b" " * (-len(jb)%4)
    binary.extend(b"\0" * (-len(binary)%4))
    body = struct.pack("<II",len(jb),0x4e4f534a)+jb+struct.pack("<II",len(binary),0x004e4942)+binary
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_bytes(struct.pack("<4sII",b"glTF",2,len(body)+12)+body)


def posed(rig, world, points, joints, weights):
    matrices = np.asarray([r.multiply(world[j.node_index], rig.inverse_bind_matrices[i])
                          for i,j in enumerate(rig.joints)]).reshape(-1,4,4).transpose(0,2,1)
    p = np.column_stack([points,np.ones(len(points))])
    vertices = np.zeros((len(points),4))
    for slot in range(4):
        vertices += np.einsum("nij,nj->ni",matrices[joints[:,slot]],p)*weights[:,slot,None]
    return vertices[:,:3]


def stats_metric():
    return {"minimumEdgeLengthRatio": float("inf"), "maximumEdgeLengthRatio":0.,
            "maxFrameP95AbsoluteEdgeStrain":0., "maxCoincidentSeparationMetres":0.,
            "maxFrameP95CoincidentSeparationMetres":0.}


def measure_strain(rig, data, newj, neww, semantic, evidence):
    points=data["POSITION"];oldj=data["JOINTS_0"].astype(int);oldw=data["WEIGHTS_0"]
    faces=data["indices"].reshape(-1,3)
    edges=np.sort(np.concatenate([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]]),axis=1)
    edges=np.unique(edges,axis=0)
    mask=semantic>.5
    inside=edges[mask[edges[:,0]] & mask[edges[:,1]]]
    boundary=edges[mask[edges[:,0]] ^ mask[edges[:,1]]]
    groups=defaultdict(list)
    for i,p in enumerate(points): groups[tuple(p)].append(i)
    pairs=[]
    for ids in groups.values():
        if len(ids)>1 and any(mask[i] for i in ids):
            for i in ids[1:]:pairs.append((ids[0],i))
    pairs=np.asarray(pairs,dtype=int).reshape(-1,2)
    needed=np.unique(np.concatenate([inside.ravel(),boundary.ravel(),pairs.ravel()]))
    remap=np.full(len(points),-1,dtype=int); remap[needed]=np.arange(len(needed))
    subset=points[needed]; sj0=oldj[needed];sw0=oldw[needed];sj1=newj[needed];sw1=neww[needed]
    edgesets={"cuffInterior":remap[inside],"cuffBoundary":remap[boundary]}
    pairs=remap[pairs]
    rest_lengths={k:np.linalg.norm(subset[e[:,0]]-subset[e[:,1]],axis=1) for k,e in edgesets.items()}
    for k in edgesets:
        keep=rest_lengths[k]>1e-6;edgesets[k]=edgesets[k][keep];rest_lengths[k]=rest_lengths[k][keep]
    nodes=rig._document["nodes"];rest=[r._node_rest_trs(n) for n in nodes]
    output=[]
    for clip in rig.clips:
        samplers=r._load_samplers(rig,clip)
        bound=[(ch,samplers[ch.sampler_index]) for ch in clip.channels if ch.path in r.TRS_PATHS]
        times=np.linspace(0,clip.duration,math.ceil(clip.duration*120)+1)
        row={"clip":clip.name,"duration":clip.duration,"samples":len(times),"before":{},"after":{}}
        for variant in ("before","after"):
            row[variant]={k:stats_metric() for k in edgesets}
        for t in times:
            worlds,_=r._pose_at(rig,nodes,rest,bound,float(t),clip.name)
            for label,j,w in [("before",sj0,sw0),("after",sj1,sw1)]:
                v=posed(rig,worlds,subset,j,w)
                gaps=np.linalg.norm(v[pairs[:,0]]-v[pairs[:,1]],axis=1) if len(pairs) else np.array([0.])
                for key,e in edgesets.items():
                    ratio=np.linalg.norm(v[e[:,0]]-v[e[:,1]],axis=1)/rest_lengths[key]
                    st=row[label][key]
                    st["minimumEdgeLengthRatio"]=min(st["minimumEdgeLengthRatio"],float(ratio.min()))
                    st["maximumEdgeLengthRatio"]=max(st["maximumEdgeLengthRatio"],float(ratio.max()))
                    st["maxFrameP95AbsoluteEdgeStrain"]=max(st["maxFrameP95AbsoluteEdgeStrain"],float(np.quantile(abs(ratio-1),.95)))
                    st["maxCoincidentSeparationMetres"]=max(st["maxCoincidentSeparationMetres"],float(gaps.max()))
                    st["maxFrameP95CoincidentSeparationMetres"]=max(st["maxFrameP95CoincidentSeparationMetres"],float(np.quantile(gaps,.95)))
        output.append(row)
    return {"sampleRateMinimumHz":120,"evaluatedVertices":len(needed),"cuffInteriorEdges":len(edgesets["cuffInterior"]),
        "cuffBoundaryEdges":len(edgesets["cuffBoundary"]),"exactCoincidentVertexPairs":len(pairs),"clips":output,
        "limitations":["Edge strain is a diagnostic, not a visual-quality verdict.",
            "Coincident pairs can span material seams; distance is reported without assuming each pair should be welded.",
            "No stance, contact, self-collision or toe-flex approval is produced."]}


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("candidate",type=Path);p.add_argument("reference",type=Path)
    p.add_argument("--out",type=Path,required=True);p.add_argument("--evidence",type=Path,required=True)
    args=p.parse_args()
    if args.out.resolve() in (args.candidate.resolve(),args.reference.resolve()):raise ValueError("Refusing to overwrite an input")
    old=r.read_rig(args.reference);candidate=r.read_rig(args.candidate)
    a,b=arrays(old),arrays(candidate)
    for key in ("POSITION","NORMAL","TEXCOORD_0","indices"):
        if not np.array_equal(a[key],b[key]):raise ValueError("Candidate must already preserve original geometry/order: "+key)
    j=b["JOINTS_0"].astype(int).copy();w=b["WEIGHTS_0"].copy()
    oldnames=[x.node_name for x in old.joints];newnames=[x.node_name for x in candidate.joints]
    semantic=np.zeros(len(j));changed=[];moved_total=0.;discarded_max=0.;per_side={}
    for side,longside in [("L","Left"),("R","Right")]:
        old_index=oldnames.index("BootFleece."+side)
        confidence=(a["WEIGHTS_0"]*(a["JOINTS_0"]==old_index)).sum(1)
        semantic=np.maximum(semantic,confidence)
        alpha=np.clip((confidence-.35)/.5,0,1);alpha=alpha*alpha*(3-2*alpha)
        shin=newnames.index("mixamorig:"+longside+"Leg")
        thighs={newnames.index("mixamorig:LeftUpLeg"),newnames.index("mixamorig:RightUpLeg")}
        side_changed=[]
        for vi in np.where(alpha>0)[0]:
            values=defaultdict(float)
            for ji,weight in zip(j[vi],w[vi]):values[int(ji)]+=float(weight)
            moved=0.
            for thigh in thighs:
                removed=values[thigh]*float(alpha[vi]);values[thigh]-=removed;moved+=removed
            if moved<=1e-10:continue
            values[shin]+=moved;moved_total+=moved
            ordered=sorted(values.items(),key=lambda x:-x[1]);discarded=sum(x[1] for x in ordered[4:])
            discarded_max=max(discarded_max,discarded);ordered=ordered[:4]
            total=sum(weight for _,weight in ordered)
            j[vi]=[x[0] for x in ordered];w[vi]=[x[1]/total for x in ordered]
            changed.append(int(vi));side_changed.append(int(vi))
        per_side[side]={"changedVertices":len(side_changed),"sourceBootFleeceMaskOverHalf":int((confidence>.5).sum())}
    w=np.asarray(w,dtype=np.float32).astype(float)
    binding=SkinBinding(b["POSITION"].tolist(),[0]*len(j),j.ravel().tolist(),w.ravel().tolist(),len(candidate.joints))
    validation=validate_binding(binding)
    if validation:raise ValueError("Upstream skin binding validation failed: "+str(validation[:3]))
    patch_weights(args.out,candidate,j,w)
    report={"status":"TRIAL_UNAPPROVED","sourceReference":str(args.reference),"input":str(args.candidate),
        "inputSha256":adapter.digest(args.candidate.read_bytes()),"output":str(args.out),"outputSha256":adapter.digest(args.out.read_bytes()),
        "method":"Original BootFleece semantic confidence ramps .35->.85; reassign only thigh influence to same-side shin",
        "changedVertexCount":len(set(changed)),"changedVertexIndices":sorted(set(changed)),"perSide":per_side,
        "removedThighWeightTotal":moved_total,"maxDiscardedWeightOnFourInfluenceReduction":discarded_max,
        "upstreamWeightValidation":{"passed":True,"failures":validation},
        "geometryAndClips":"Untouched; independent preservation comparison still required",
        "doesNotAddress":["Stance-width motion", "Root height/floor penetration", "Full-character rig quality"]}
    args.evidence.mkdir(parents=True,exist_ok=True)
    adapter.save(args.evidence/"trial.json",report)
    metrics=measure_strain(candidate,b,j,w,semantic,args.evidence)
    adapter.save(args.evidence/"strain-and-seams.json",metrics)
    print(json.dumps({k:v for k,v in report.items() if k!="changedVertexIndices"},indent=2))
    print(json.dumps(metrics,indent=2))


if __name__=="__main__":main()

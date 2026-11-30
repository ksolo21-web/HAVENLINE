#!/usr/bin/env python3
"""Fit the selected character, using measured source-specific landmarks.

This is a local custom humanoid, not Meshy service output or a Mixamo-axis rig.
All export rest frames are identity in original glTF coordinates.
"""
import argparse, hashlib, json, sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools'))
from inspect_glb_source import SourceGLB


def build(source, out):
    source, out = Path(source), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    body = json.loads((ROOT/'evidence/anatomy_fit/body-landmarks.json').read_text())
    hands = json.loads((ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json').read_text())
    js=[]; ids={}; tails={}; finger_map={}; frames={}
    for name, a in body['landmarks'].items():
        ids[name]=len(js)
        js.append({'name': name, 'parent': ids[a['parent']] if a['parent'] else None,
                   'rest_translation': a['position'], 'rest_rotation':[0,0,0,1], 'rest_scale':[1,1,1],
                   'deform': name not in ['Root','HeadEnd','Palm.L','Palm.R','ToeEnd.L','ToeEnd.R']})
    for a,b in [('Hips','Spine'),('Spine','Chest'),('Chest','UpperChest'),('UpperChest','Neck'),('Neck','Head'),('Head','HeadEnd')]: tails[a]=b
    for side in ['L','R']:
        for a,b in [('Clavicle','UpperArm'),('UpperArm','Forearm'),('Forearm','Hand'),('Hand','Palm'),('UpperLeg','LowerLeg'),('LowerLeg','Foot'),('Foot','Toe'),('Toe','ToeEnd')]: tails[a+'.'+side]=b+'.'+side
        for digit, d in hands['hands'][side]['digits'].items():
            stations=['CMC','MCP','IP','tip'] if digit=='thumb' else ['MCP','PIP','DIP','tip']
            prefix=digit.capitalize()
            names=[]
            for i,station in enumerate(stations):
                name=f'{prefix}{i+1}.{side}' if i<3 else f'{prefix}Tip.{side}'
                parent=names[-1] if names else 'Hand.'+side
                ids[name]=len(js); names.append(name)
                item=d['joints'][station]
                js.append({'name':name,'parent':ids[parent], 'rest_translation':item['position'],
                           'rest_rotation':[0,0,0,1], 'rest_scale':[1,1,1], 'deform':i<3})
                if i<3: frames[name]=item.get('rest_frame',{})
                if i: tails[names[-2]]=name
            finger_map[('left' if side=='L' else 'right')+'.'+digit]=names[:3]
    # Local deformation supports preserve the Meshy rest surface while allowing
    # its bulky coat/glove and trouser folds room during the authored movement.
    # These are explicit custom rig joints, not a claimed Mixamo template.
    for side in ['L','R']:
        for name,parent in [('SleeveSupport','UpperArm'),('FrontHem','Hips'),('BackHem','Hips'),('ThumbSupport','Thumb1'),('KneeSupport','LowerLeg')]:
            full=name+'.'+side;pn=parent if parent=='Hips' else parent+'.'+side
            pivot=js[ids[pn]]['rest_translation'] if parent!='Hips' else js[ids['UpperLeg.'+side]]['rest_translation']
            ids[full]=len(js);js.append({'name':full,'parent':ids[pn],'rest_translation':pivot,'rest_rotation':[0,0,0,1],'rest_scale':[1,1,1],'deform':True,'corrective_support':True})
    for j in js:
        name=j['name']; pos=np.array(j['rest_translation'])
        j['bone_tail']=js[ids[tails[name]]]['rest_translation'] if name in tails else (pos+np.array([0,.012,0])).tolist()
    m=SourceGLB(source);pr=m.j['meshes'][0]['primitives'][0];at=pr['attributes']
    pos=m.acc(at['POSITION']);tri=m.acc(pr['indices']).reshape(-1,3)
    unique,inv=np.unique(pos,axis=0,return_inverse=True)
    # The repair exporter keeps obsolete source rows as an exact, unreferenced
    # prefix. They must not become isolated vertices in a heat solve.
    used_unique=np.unique(inv[tri]);remap=np.full(len(unique),-1,np.int64);remap[used_unique]=np.arange(len(used_unique))
    unique=unique[used_unique];inv=remap[inv]
    np.savez_compressed(out/'bind_mesh.npz',positions=unique, triangles=inv[tri], original_to_unique=inv, original_positions=pos, referenced_original=np.unique(tri))
    payload={'source_sha256':hashlib.sha256(m.bytes).hexdigest(), 'original_meshy_source_sha256':body['source_sha256'],
             'provenance':{'authoring':'Offline-authored custom humanoid fit to selected Meshy A; no Meshy rig service job','original_meshy_source_sha256':body['source_sha256']},
             'joints':js,'clips':[], 'weights_npz':'weights.npz','animations_npz':'animations.npz'}
    (out/'rig.json').write_text(json.dumps(payload,indent=2)+'\n')
    (out/'semantics.json').write_text(json.dumps({'fingers':finger_map,'finger_rest_frames':frames},indent=2)+'\n')
    print(json.dumps({'joints':len(js),'deform_bones':sum(j['deform'] for j in js),'unique_vertices':len(unique),'out':str(out)}))

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('source');p.add_argument('out');a=p.parse_args();build(a.source,a.out)

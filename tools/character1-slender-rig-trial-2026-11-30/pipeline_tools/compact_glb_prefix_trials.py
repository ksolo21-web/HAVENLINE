#!/usr/bin/env python3
"""Losslessly retain attribute-only trial GLBs as deltas from one archived base.

Each supported child keeps the base BIN chunk as an exact prefix. The compact
data stores the child's original padded JSON chunk and complete BIN suffix.
Reconstruction must match the original whole-GLB SHA-256. This is a storage
representation, with no geometry/material/rig quality conclusion.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
BASE='local_rig/character1-slender-rig-v07.glb'
BASE_SHA='7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f'
TRIALS=[
 ('evidence/rig_v07/cap_uv_repair/v01/cap-uv-trial.glb','a27a5f49fb3da747a7b7886be34c87e91be9c84bfe41d97f52a3664962bd7edd'),
 ('evidence/rig_v07/cap_uv_repair/v02/cap-uv-trial.glb','f7816e3e6a611b7ba46518b8d93d74939781ae3147d58767f97dedd3952023a5'),
 ('evidence/rig_v07/cap_normal_repair/v01/cap-normal-trial.glb','34bbed8127f6a7123f3ca900f3d0859c9620e5cf49b333f84a605bce19b21d80'),
 ('evidence/rig_v07/cap_normal_repair/v02/cap-normal-trial.glb','415741740b4dc3e89bf99afe95338777eef3afb257b9b836aae32fce0d172c3f')]


def sha(data):return hashlib.sha256(data).hexdigest()
def file_sha(path):return sha(Path(path).read_bytes())


def chunks(data):
    assert struct.unpack_from('<III',data)==(0x46546c67,2,len(data))
    position=12;found=[]
    while position<len(data):
        length,kind=struct.unpack_from('<II',data,position)
        found.append((kind,data[position+8:position+8+length]));position+=8+length
    assert position==len(data) and [kind for kind,_ in found]==[0x4e4f534a,0x004e4942]
    return found[0][1],found[1][1]


def rebuild(base_binary, json_chunk, binary_suffix):
    binary=base_binary+binary_suffix
    total=12+8+len(json_chunk)+8+len(binary)
    return struct.pack('<III',0x46546c67,2,total)+struct.pack('<II',len(json_chunk),0x4e4f534a)+json_chunk+struct.pack('<II',len(binary),0x004e4942)+binary


def main(args):
    root=args.workroot.resolve();folder=args.destination.resolve()
    base=(root/BASE).read_bytes();assert sha(base)==BASE_SHA
    _,base_binary=chunks(base)
    if args.mode=='create':
        if folder.exists():raise FileExistsError(folder)
        folder.mkdir(parents=True)
        records=[]
        for index,(relative,digest) in enumerate(TRIALS):
            data=(root/relative).read_bytes();assert sha(data)==digest
            js,binary=chunks(data);assert binary[:len(base_binary)]==base_binary
            suffix=binary[len(base_binary):]
            restored=rebuild(base_binary,js,suffix);assert restored==data and sha(restored)==digest
            path=folder/f'trial-{index:02d}-exact-delta.npz'
            np.savez_compressed(path,json_chunk=np.frombuffer(js,dtype=np.uint8),binary_suffix=np.frombuffer(suffix,dtype=np.uint8))
            with np.load(path,allow_pickle=False) as z:
                replay=rebuild(base_binary,z['json_chunk'].tobytes(),z['binary_suffix'].tobytes())
            assert replay==data and sha(replay)==digest
            records.append({'original_relative_path':relative,'original_sha256':digest,'original_bytes':len(data),
                'delta_file':path.name,'delta_sha256':file_sha(path),'delta_bytes':path.stat().st_size,
                'padded_json_chunk_bytes':len(js),'base_binary_prefix_bytes':len(base_binary),
                'appended_binary_bytes':len(suffix),'whole_original_glb_reconstruction_byte_exact':True})
        report={'status':'FOUR_FROZEN_TRIAL_GLBS_LOSSLESSLY_RECONSTRUCTED',
            'base_relative_path':BASE,'base_sha256':BASE_SHA,'script_sha256':file_sha(__file__),
            'trials':records,'original_glb_bytes':sum(x['original_bytes'] for x in records),
            'compact_delta_bytes':sum(x['delta_bytes'] for x in records),
            'scope':'Exact data storage only. Diagnostic UV/normal trials remain unapproved and failed appearance evidence is retained separately.',
            'quality_approval':'NOT_PROVIDED'}
        (folder/'manifest.json').write_text(json.dumps(report,indent=2)+'\n')
        print(json.dumps({k:v for k,v in report.items() if k!='trials'},indent=2))
    else:
        if args.output_root is None:raise ValueError('restore requires --output-root')
        report=json.loads((folder/'manifest.json').read_text())
        assert report['base_sha256']==BASE_SHA
        for item in report['trials']:
            path=folder/item['delta_file'];assert file_sha(path)==item['delta_sha256']
            with np.load(path,allow_pickle=False) as z:
                data=rebuild(base_binary,z['json_chunk'].tobytes(),z['binary_suffix'].tobytes())
            assert sha(data)==item['original_sha256']
            output=args.output_root.resolve()/item['original_relative_path']
            if output.exists():raise FileExistsError(output)
            output.parent.mkdir(parents=True,exist_ok=True);output.write_bytes(data)
            assert file_sha(output)==item['original_sha256']
            print(json.dumps({'restored':str(output),'sha256':item['original_sha256']}))


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode',choices=['create','restore']);parser.add_argument('--workroot',type=Path,default=ROOT)
    parser.add_argument('--destination',type=Path,required=True);parser.add_argument('--output-root',type=Path)
    main(parser.parse_args())

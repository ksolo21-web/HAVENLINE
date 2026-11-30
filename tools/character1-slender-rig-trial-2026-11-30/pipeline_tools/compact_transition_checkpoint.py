#!/usr/bin/env python3
"""Lossless checkpoint representation for frozen transition P/N archives.

Keep every non-surface array and exact source identities. Rebuild P/N using the
pinned original skin evaluation, then the original addition order for grounding.
Creation requires original arrays AND entire reconstructed NPZ hashes to match.
Original files are never replaced; restore writes only to an explicit new root.
"""
import os
for name in ('OMP_NUM_THREADS','OPENBLAS_NUM_THREADS','MKL_NUM_THREADS'):
    os.environ[name]='1'
import argparse
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import zlib

import numpy as np

HERE=Path(__file__).resolve().parent
ROOT=HERE.parent
sys.path.insert(0,str(HERE))
from measure_cap_boundary_normals import DataGLB
from offline_transition_mixer import OfflineMixer

MODEL='local_rig/character1-slender-rig-v07.glb'
MODEL_SHA='7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f'
MIXER_SHA='0db9e0a089fcf3db2529727cb93e8fab3ef083bd76a09483046238207ce88b5d'


def sha(path):
    h=hashlib.sha256()
    with Path(path).open('rb') as stream:
        while chunk:=stream.read(4*1024*1024):h.update(chunk)
    return h.hexdigest()


def array_sha(array):return hashlib.sha256(np.ascontiguousarray(array).tobytes()).hexdigest()
def read(path):return json.loads(Path(path).read_text())
def write(path,value):Path(path).write_text(json.dumps(value,indent=2)+'\n')


def model_for(root):
    assert sha(root/MODEL)==MODEL_SHA
    assert sha(HERE/'offline_transition_mixer.py')==MIXER_SHA
    return OfflineMixer(DataGLB(root/MODEL))


def raw_surface(mixer,values):
    count=len(values['global_matrices']);rows=len(mixer.model.pos)
    positions=np.empty((count,rows,3),dtype=np.float64)
    normals=np.empty_like(positions)
    for i,worlds in enumerate(values['global_matrices']):
        positions[i],normals[i]=mixer.skin(worlds)
    return positions,normals


def ordered(values,positions,normals,order):
    all_values=dict(values,positions=positions,normals=normals)
    assert set(all_values)==set(order)
    return {name:all_values[name] for name in order}


def inspect_arrays(arrays):
    return {name:{'dtype':str(array.dtype),'shape':list(array.shape),'sha256':array_sha(array)} for name,array in arrays.items()}


def assert_arrays(values,metadata):
    assert list(values)==metadata['array_order']
    for name,value in values.items():
        spec=metadata['arrays'][name]
        assert str(value.dtype)==spec['dtype'] and list(value.shape)==spec['shape']
        assert array_sha(value)==spec['sha256'],name


def create(args):
    root=args.workroot.resolve();out=args.destination.resolve()
    if out.exists():raise FileExistsError(out)
    out.mkdir(parents=True)
    mixer=model_for(root)
    rawroot=root/'evidence/rig_v07/transitions/raw'
    groundroot=root/'evidence/rig_v07/transitions/grounded'
    rawmanifest=read(rawroot/'manifest.json');groundmanifest=read(groundroot/'manifest.json')
    assert rawmanifest['candidateSha256']==groundmanifest['candidateSha256']==MODEL_SHA
    report={'status':'IN_PROGRESS_LOSSLESS_CHECKPOINT_REPLAY',
        'candidate_relative_path':MODEL,'candidate_sha256':MODEL_SHA,
        'mixer_sha256':MIXER_SHA,'script_sha256':sha(__file__),
        'numpy_version':np.__version__,'zlib_version':zlib.ZLIB_VERSION,
        'raw_manifest_sha256':sha(rawroot/'manifest.json'),
        'grounded_manifest_sha256':sha(groundroot/'manifest.json'),
        'cases':[],'quality_approval':'NOT_PROVIDED'}
    for case in rawmanifest['cases']:
        name=case['directory'];groundcase=next(c for c in groundmanifest['cases'] if c['directory']==name)
        rawpath=rawroot/name/case['arrayFile'];groundpath=groundroot/name/groundcase['correctedArchive']
        assert sha(rawpath)==case['arraySha256'] and sha(groundpath)==groundcase['correctedArchiveSha256']
        caseout=out/name;caseout.mkdir()
        with np.load(rawpath,allow_pickle=False) as archive:
            original={key:archive[key] for key in archive.files}
        rawkeep={k:v for k,v in original.items() if k not in ['positions','normals']}
        compact=caseout/'raw-keys-and-matrices.npz';np.savez_compressed(compact,**rawkeep)
        positions,normals=raw_surface(mixer,rawkeep)
        assert np.array_equal(positions,original['positions'])
        assert np.array_equal(normals,original['normals'])
        rawmeta={'original_relative_path':str(rawpath.relative_to(root)),
            'original_npz_sha256':sha(rawpath),'original_npz_bytes':rawpath.stat().st_size,
            'compact_relative_path':str(compact.relative_to(out)),'compact_sha256':sha(compact),
            'compact_bytes':compact.stat().st_size,'array_order':list(original),
            'arrays':inspect_arrays(original),'all_reconstructed_array_values_exact':True}
        with tempfile.TemporaryDirectory(prefix='character1-transition-replay-') as tmp:
            restored=Path(tmp)/'raw.npz'
            np.savez_compressed(restored,**ordered(rawkeep,positions,normals,rawmeta['array_order']))
            rawmeta['reconstructed_complete_npz_sha256']=sha(restored)
            assert rawmeta['reconstructed_complete_npz_sha256']==rawmeta['original_npz_sha256']
        del original
        with np.load(groundpath,allow_pickle=False) as archive:
            original={key:archive[key] for key in archive.files}
        groundkeep={k:v for k,v in original.items() if k not in ['positions','normals']}
        compact=caseout/'grounded-keys-and-matrices.npz';np.savez_compressed(compact,**groundkeep)
        grounded=positions.copy();grounded[:,:,1]+=groundkeep['ground_lift_y'][:,None]
        assert np.array_equal(grounded,original['positions'])
        assert np.array_equal(normals,original['normals'])
        groundmeta={'original_relative_path':str(groundpath.relative_to(root)),
            'original_npz_sha256':sha(groundpath),'original_npz_bytes':groundpath.stat().st_size,
            'compact_relative_path':str(compact.relative_to(out)),'compact_sha256':sha(compact),
            'compact_bytes':compact.stat().st_size,'array_order':list(original),
            'arrays':inspect_arrays(original),'all_reconstructed_array_values_exact':True}
        with tempfile.TemporaryDirectory(prefix='character1-transition-replay-') as tmp:
            restored=Path(tmp)/'grounded.npz'
            np.savez_compressed(restored,**ordered(groundkeep,grounded,normals,groundmeta['array_order']))
            groundmeta['reconstructed_complete_npz_sha256']=sha(restored)
            assert groundmeta['reconstructed_complete_npz_sha256']==groundmeta['original_npz_sha256']
        del original
        assert sha(rawpath)==rawmeta['original_npz_sha256'] and sha(groundpath)==groundmeta['original_npz_sha256']
        report['cases'].append({'directory':name,'sample_count':len(positions),'raw':rawmeta,'grounded':groundmeta})
        write(out/'manifest.partial.json',report)
        print(json.dumps({'completed_cases':len(report['cases']),'case':name,'raw_npz_byte_exact':True,
            'grounded_npz_byte_exact':True,'compact_bytes':rawmeta['compact_bytes']+groundmeta['compact_bytes']}),flush=True)
    report['status']='ALL_EIGHT_ORIGINAL_NPZ_FILES_LOSSLESSLY_RECONSTRUCTED'
    report['original_npz_bytes']=sum(c[k]['original_npz_bytes'] for c in report['cases'] for k in ['raw','grounded'])
    report['compact_npz_bytes']=sum(c[k]['compact_bytes'] for c in report['cases'] for k in ['raw','grounded'])
    report['all_original_arrays_and_complete_npz_hashes_match']=True
    report['reconstruction_rule']='Raw P/N from exact v07 and saved raw globals through pinned OfflineMixer.skin. Ground P is raw P.copy() followed by [:,:,1]+=ground_lift_y[:,None]; normals raw exact. Reconstruct with original NPZ key order.'
    report['limits']=['A future NumPy/zlib environment can change ZIP encoding; exact per-array hashes remain the numerical replay authority, and any container hash mismatch must be reported rather than rewritten into old manifests.',
        'This is storage/replay verification, not animation, collision, material or character approval.']
    assert sha(root/MODEL)==MODEL_SHA
    write(out/'manifest.json',report)
    print(json.dumps({k:report[k] for k in ['status','original_npz_bytes','compact_npz_bytes','all_original_arrays_and_complete_npz_hashes_match']},indent=2),flush=True)


def restore(args):
    compactroot=args.destination.resolve();report=read(compactroot/'manifest.json')
    assert report['status']=='ALL_EIGHT_ORIGINAL_NPZ_FILES_LOSSLESSLY_RECONSTRUCTED'
    mixer=model_for(args.workroot.resolve());target=args.output_root.resolve()
    for case in report['cases']:
        values={}
        for mode in ['raw','grounded']:
            metadata=case[mode];path=compactroot/metadata['compact_relative_path']
            assert sha(path)==metadata['compact_sha256']
            with np.load(path,allow_pickle=False) as archive:values[mode]={k:archive[k] for k in archive.files}
        positions,normals=raw_surface(mixer,values['raw'])
        grounded=positions.copy();grounded[:,:,1]+=values['grounded']['ground_lift_y'][:,None]
        for mode,p in [('raw',positions),('grounded',grounded)]:
            metadata=case[mode];arrays=ordered(values[mode],p,normals,metadata['array_order'])
            assert_arrays(arrays,metadata)
            path=target/metadata['original_relative_path']
            if path.exists():raise FileExistsError(path)
            path.parent.mkdir(parents=True,exist_ok=True);np.savez_compressed(path,**arrays)
            if sha(path)!=metadata['original_npz_sha256']:
                raise RuntimeError('Arrays match but NPZ encoding differs; preserve new bytes separately and use an explicit rebound manifest: '+str(path))
            print(json.dumps({'restored':str(path),'sha256':sha(path),'exact_original_npz_bytes':True}),flush=True)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode',choices=['create','restore'])
    parser.add_argument('--workroot',type=Path,default=ROOT)
    parser.add_argument('--destination',type=Path,required=True)
    parser.add_argument('--output-root',type=Path)
    args=parser.parse_args()
    if args.mode=='restore' and args.output_root is None:parser.error('restore requires --output-root')
    (create if args.mode=='create' else restore)(args)

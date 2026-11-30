"""Variant B (rig-tool comparison): hand vertices (dominant bone LeftHand*/RightHand* in the baseline) take Blender
bone-heat weights (top-4, renormalised); everything else keeps the baseline (Meshy rig + v3 hand-fix weights).
Writes mobile_work/mobile_arrays_heat.npz (same mesh/UV, different J/W)."""
import numpy as np, json
from pygltflib import GLTF2
from scipy.spatial import cKDTree
H='/workspace/c1-rig-test/handfix-loom/'
A=dict(np.load(H+'mobile_work/mobile_arrays.npz')); h=np.load(H+'rigcmp/heat_full.npz')
g=GLTF2().load(H+'mobile/c1_coatA_mobile_rigged.glb'); jn=[g.nodes[j].name for j in g.skins[0].joints]
norm=lambda n: n.replace('mixamorig:','').replace('mixamorig_','')
jidx={norm(n):i for i,n in enumerate(jn)}
cols=np.array([jidx.get(norm(str(n)),-1) for n in h['names']]); assert (cols>=0).all(), 'bone name mismatch'
d,k=cKDTree(h['co']).query(A['P']); print('pos match max err m',d.max())
assert d.max()<1e-4
Wh=h['W'][k]
dom=np.array([norm(jn[A['J'][v,np.argmax(A['W'][v])]]) for v in range(len(A['P']))])
hand=np.array([n.startswith('LeftHand') or n.startswith('RightHand') for n in dom])
J=A['J'].copy(); W=A['W'].copy()
for v in np.where(hand)[0]:
    o=np.argsort(-Wh[v])[:4]; w=Wh[v,o]
    if w.sum()<=0: continue
    J[v]=cols[o]; W[v]=w/w.sum()
A['J']=J.astype(np.uint8); A['W']=W.astype(np.float32)
np.savez(H+'mobile_work/mobile_arrays_heat.npz',**A); print('hand verts rebound',int(hand.sum()))

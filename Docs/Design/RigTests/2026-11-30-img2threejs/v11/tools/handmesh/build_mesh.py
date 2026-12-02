"""build loops mesh: usage build_mesh.py out.npz"""
import sys; sys.path.insert(0,'/tmp/c1dbg/hm'); from hm import *; from meshops import *
A=dict(np.load('/workspace/c1-rig-test/handfix-loom/mobile_work/arr_v5c.npz')); h=HM(); n0=len(A['P'])
for side in ['Left','Right']:
    A,k=add_loops(A,h.m,side,['Index','Middle','Ring','Pinky'],[-0.004,0.0,0.004],100,0.02); print(side,k)
A=collapse_short(A,n0); print('tris',len(A['F']),'verts',len(A['P']),len(A['region_f']))
np.savez(sys.argv[1],**A)

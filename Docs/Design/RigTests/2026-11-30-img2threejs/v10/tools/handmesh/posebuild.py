import json
from hm import fpose
def full_pose(side,d):
    p=fpose(side,{k:tuple(v) for k,v in d['pose'].items()},d.get('thumb',{}))
    for f,z in d.get('spread',{}).items(): p[f'{side}Hand{f}1']=[['z',z]]+p[f'{side}Hand{f}1']
    return p

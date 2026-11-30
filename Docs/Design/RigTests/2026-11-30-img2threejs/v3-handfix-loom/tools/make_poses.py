"""Hand test poses (bone-local rotations, applied as rest * R(axis,deg); x = flex, z = spread). Same JSON drives Godot."""
import json
def side_pose(side,mcp,pip,dip,thumb=(0,0,0),spread=None):
    p={}
    for f in ['Index','Middle','Ring','Pinky']:
        r1=[['x',mcp[f] if isinstance(mcp,dict) else mcp]]
        if spread and f in spread: r1=[['z',spread[f]*(1 if side=='Left' else -1)]]+r1
        p[f'{side}Hand{f}1']=r1; p[f'{side}Hand{f}2']=[['x',pip[f] if isinstance(pip,dict) else pip]]; p[f'{side}Hand{f}3']=[['x',dip[f] if isinstance(dip,dict) else dip]]
    for k,a in zip((1,2,3),thumb): p[f'{side}HandThumb{k}']=[['x',a]]
    return p
def both(**kw):
    d={}
    for s in ('Left','Right'): d.update(side_pose(s,**kw))
    return d
P={'rest':{},
   'spread':both(mcp=0,pip=0,dip=0,spread={'Index':12,'Middle':0,'Ring':-8,'Pinky':-16}),
   'curl':both(mcp=40,pip=60,dip=40,thumb=(10,20,20)),
   'fist':both(mcp={'Index':80,'Middle':82,'Ring':84,'Pinky':86},pip=95,dip=60,thumb=(25,35,35))}
json.dump(P,open('/workspace/c1-rig-test/handfix-loom/work/poses_base.json','w'),indent=1); print(list(P))

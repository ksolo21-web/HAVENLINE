import itertools,json,sys
import numpy as np
from scipy.spatial import cKDTree
from pathlib import Path
p=Path(sys.argv[1])
doc=json.loads(next(l[12:] for l in (p/'parity.log').read_text().splitlines() if l.startswith('T11_PREWARM ')))['info']
def corners(side,s):
 def read(ext,dtype,n):
  return np.fromfile(p/'isolated'/f'oracle-{side}'/(s['id']+'.'+ext),dtype=dtype).reshape(-1,n)
 v=read('pos','<f4',3); uv=read('uv','<f4',2); n=read('norm','<f4',3)
 ix=read('ind','<i4',3) if (p/'isolated'/f'oracle-{side}'/(s['id']+'.ind')).stat().st_size else np.arange(len(v)).reshape(-1,3)
 return np.concatenate([v[ix],uv[ix],n[ix]],axis=2).astype('f8')
L={s['id']:(s,corners('source',s)) for s in doc['source']}
R={s['id']:(s,corners('cooked',s)) for s in doc['cooked']}
def bounds(a):return np.stack((a[:,:,:3].min(axis=(0,1)),a[:,:,:3].max(axis=(0,1))))
def fuse(a):
 # 3 cyclic rotations; no winding flips.
 return np.concatenate([np.roll(a,k,axis=1) for k in range(3)],axis=0)
def order_match(a,b):
 aa=fuse(a)
 # Matching weights favor same geometric/UV embedding, then normals.
 cmp=np.array([1,1,1,.2,.2,.0003,.0003,.0003])
 tree=cKDTree((aa*cmp).reshape(-1,24))
 _, keys=tree.query((b*cmp).reshape(-1,24), k=1,workers=1)
 err=np.abs(aa[keys]-b).max(axis=(0,1))
 return {'position':float(err[:3].max()),'uv':float(err[3:5].max()),'normal':float(err[5:].max())}
comparisons=[]
for count in sorted(set(s['triangle_count'] for s,a in L.values())):
 lx=[(s,a) for s,a in L.values() if s['triangle_count']==count]
 rx=[(s,a) for s,a in R.values() if s['triangle_count']==count]
 assign=min(itertools.permutations(rx),key=lambda perm:sum(np.abs(bounds(a)-bounds(b)).max() for (_,a),(_,b) in zip(lx,perm)))
 for (s,a),(t,b) in zip(lx,assign):
  assert len(a)==len(b)==count
  f=order_match(a,b); r=order_match(b,a)
  ac={k:max(f[k],r[k]) for k in f}
  map_probes={}
  for k in s['maps'].keys() & t['maps'].keys():
   x=np.array(s['pixels'].get(k,[]));y=np.array(t['pixels'].get(k,[]))
   if not len(x) or len(x)!=len(y):map_probes[k]=None;continue
   dif=np.abs(x-y)
   map_probes[k]={'sampled_rgba_channels':len(dif),'max_abs':float(dif.max()),'mae':float(dif.mean())}
  comps={k:s[k]==t[k] for k in ('relative','material','roughness','metallic','maps')}
  comparisons.append({'tris':count,'source':s['id'],'cooked':t['id'],'symmetric_surface_witness':ac,'material_matches':comps,'texture_samples':map_probes})
receipt={'scope':'Orientation-preserving joint position/UV/normal nearest corner-triplet witness, bidirectional; same per-surface counts and bounds-linked matching; evaluates exact transforms and PBR scalars/texture dimensions and 15 by 15 regularly distributed decoded pixel probes where available. Not a pixel-for-pixel render or canonical multiset with correspondence uniqueness.','comparisons':comparisons}
(p/'geometry-parity.json').write_text(json.dumps(receipt,indent=2)+'\n')
print('max errors', {k:max(c['symmetric_surface_witness'][k] for c in comparisons) for k in ('position','uv','normal')})
print('all scalars same',all(all(c['material_matches'].values()) for c in comparisons))
M=[v for c in comparisons for v in c['texture_samples'].values()]
print('textures tested',sum(v is not None for v in M),'/',len(M), 'max abs if sampled',max((v['max_abs'] for v in M if v),default=None))
assert sum(c['tris'] for c in comparisons)==124440 and len(comparisons)==12, "exact triangle/surface set is required"
checks={
 'oriented_corner_positions_within_0.00004_local_units': all(c['symmetric_surface_witness']['position']<=.00004 for c in comparisons),
 'per_corner_uv_within_0.00002':all(c['symmetric_surface_witness']['uv']<=.00002 for c in comparisons),
 'per_corner_normal_component_within_0.008':all(c['symmetric_surface_witness']['normal']<=.008 for c in comparisons),
 'all_transforms_and_pbr_scalars_equal':all(all(c['material_matches'].values()) for c in comparisons),
 'at_least_sixteen_map_slots_exact_225_sample_rgba':len(M)==16 and all(v is not None and v['sampled_rgba_channels']==900 and v['max_abs']==0. for v in M),
}
receipt['checks']=checks
(p/'geometry-parity.json').write_text(json.dumps(receipt,indent=2)+'\n')
assert all(checks.values()), checks

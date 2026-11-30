import sys,pathlib,json,hashlib,math
import numpy as np
sys.path.insert(0,str(pathlib.Path(__file__).parent));from full_cycle import GLB
B=pathlib.Path('/workspace/scratch/5965ad90f4e4');p3=B/'meshy_output/havenline-character-copy/adapted_candidate_v3/Havenline-Character1-Img2-Adapted-Copy-v3.glb';p4=B/'meshy_output/havenline-character-copy/adapted_candidate_v4/Havenline-Character1-Img2-Adapted-Copy-v4.glb';m3=GLB(p3);m4=GLB(p4)
def info(p):return {'path':str(p),'sha256':hashlib.sha256(p.read_bytes()).hexdigest()}
def imagehashes(m):
 r=[]
 for i in m.j['images']:
  b=m.j['bufferViews'][i['bufferView']];s=b.get('byteOffset',0);r.append(hashlib.sha256(m.bin[s:s+b['byteLength']]).hexdigest())
 return r
result={'reviewed_asset':info(p3),'current_candidate':info(p4),'static':{},'clips':[]}
for k in ['nodes','skins','meshes','materials','textures','samplers','images']:
 result['static'][k+'_json_equal']=m3.j.get(k)==m4.j.get(k)
for k in ['pos','norm','uv','faces','joints','weights','ibm']:
 x,y=getattr(m3,k),getattr(m4,k);result['static'][k+'_array_bytes_equal']=x.dtype==y.dtype and x.shape==y.shape and x.tobytes()==y.tobytes()
result['static']['image_binary_hashes_equal']=imagehashes(m3)==imagehashes(m4)
for name in ['Walk','Run']:
 a3=next(a for a in m3.j['animations'] if a['name']==name);a4=next(a for a in m4.j['animations'] if a['name']==name);changes=[]
 for ch3,ch4 in zip(a3['channels'],a4['channels']):
  s3=a3['samplers'][ch3['sampler']];s4=a4['samplers'][ch4['sampler']]
  same=ch3['target']==ch4['target'] and s3.get('interpolation','LINEAR')==s4.get('interpolation','LINEAR') and all(m3.acc(s3[k]).tobytes()==m4.acc(s4[k]).tobytes() for k in ['input','output'])
  if not same:changes.append({'joint':m4.j['nodes'][ch4['target']['node']]['name'],'path':ch4['target']['path']})
 result['clips'].append({'name':name,'channel_count_equal':len(a3['channels'])==len(a4['channels']),'differing_channels':changes,'all_channel_values_times_targets_interpolation_equal':not changes})
 if name=='Walk':
  i3=next(i for i,a in enumerate(m3.j['animations']) if a['name']==name);i4=next(i for i,a in enumerate(m4.j['animations']) if a['name']==name);tt=np.linspace(0,m4.duration(i4),math.ceil(m4.duration(i4)*120)+1);maxp=maxn=0.;exact=True
  for t in tt:
   p,n=m3.pose(i3,float(t));q,r=m4.pose(i4,float(t));maxp=max(maxp,float(np.max(np.abs(p-q))));maxn=max(maxn,float(np.max(np.abs(n-r))));exact=exact and np.array_equal(p,q) and np.array_equal(n,r)
  result['clips'][-1].update({'pose_samples':len(tt),'sample_hz':120,'all_positions_and_normals_array_equal':exact,'maximum_absolute_position_delta':maxp,'maximum_absolute_normal_delta':maxn})
result['valid_reuse']={'Walk_complete_cycle_renders':all(result['static'].values()) and result['clips'][0]['all_channel_values_times_targets_interpolation_equal'] and result['clips'][0]['all_positions_and_normals_array_equal'],'rest_PBR_renders':all(result['static'].values()),'Run_complete_cycle_renders':False,'blend_transition_renders':False}
result['evidence_paths']={'Walk':str(B/'critic_evidence/adapted_v3/Walk'),'rest_PBR':'/dev/shm/5965ad90f4e4-v3-pbr','new_Run':str(B/'critic_evidence/adapted_v4/Run'),'new_blends':'/dev/shm/5965ad90f4e4-v4-transitions'}
out=B/'critic_evidence/adapted-v4-evidence-equivalence.json';out.write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2))

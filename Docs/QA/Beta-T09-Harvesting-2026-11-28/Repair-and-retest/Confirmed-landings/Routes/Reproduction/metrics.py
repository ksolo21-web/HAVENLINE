from pathlib import Path
import sys,json,math
path=Path(sys.argv[1]);r=json.loads((path/'Route.json').read_text());s=r['samples'];base=Path('/dev/shm/t09-earned-c4/43bb3ba45977c79d8ef5c45f04ae8574529125ba')/r['route'];prev=json.loads((base/'Route.json').read_text())
def moments(rows, f):
 return [(x['tick'],x.get('movie_process')) for x in rows if f(x)]
def first(p):return p[0] if p else None
claim=[x for x in s if x['objective'].startswith('Delivered ·')]
out={'scene':r['scene'],'route':r['route'],'duration_ticks':s[-1]['tick'],'matching_physics':{'lead_xyz_every_render_interval':[x['position'] for x in prev['samples']]==[x['position'] for x in s],'all_native_field_event_payloads':r['events']==prev['events'],'all_physical_transfers':r['physical_landings']==prev['physical_landings']},'first_pickup':first(moments(s,lambda x:x.get('pickup_spoken','').startswith('Pack +'))),'first_attack_warning':first(moments(s,lambda x:x['warning']=='Wolf attacking' and x['visible_warning'])),'first_damage':first(moments(s,lambda x:x['damage'] and x['visible_warning'])),'first_partial':first(moments(s,lambda x:x['objective'].startswith('Unloading ·'))),'first_final':first(moments(s,lambda x:x['objective'].startswith('Delivered ·'))),'settled_receipts':list(dict.fromkeys(x['objective'] for x in claim)),'first_combined_pickup_and_choice':first(moments(s,lambda x:x['choice_visible'] and x.get('pickup_spoken','').startswith('Pack +'))),'C4_source_contact':next((x for x in s if x.get('choice_contact',{}).get('on_screen') and x.get('wolf_bounds')),None)}
distances=[math.dist(a['position'],b['position']) for a,b in zip(prev['samples'],s)]
out['matching_physics']['maximum_position_delta_m']=max(distances)
out['matching_physics']['equivalent_ordinary_travel_within_1mm']=len(prev['samples'])==len(s) and max(distances)<=0.001
(path/'Timed-feedback.json').write_text(json.dumps(out,indent=2)+'\n')
print(str(path),{k:v for k,v in out.items() if k!='C4_source_contact'})

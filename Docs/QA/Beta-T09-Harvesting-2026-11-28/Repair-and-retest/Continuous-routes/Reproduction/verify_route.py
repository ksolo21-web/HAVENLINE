from pathlib import Path
from collections import Counter
import json,sys,math,hashlib
q=Path(sys.argv[1]); r=json.loads((q/'Route.json').read_text()); samples=r['samples']; labels=r['labels']; bank=r['route']=='east'; track=['metal','fuel'] if bank else ['wood','stone']; marks={x['step']:x for x in labels}; gate='gate-east' if bank else 'gate-south'; events=Counter(x['event'] for x in r['events']); delta={k:r['final_stored'][k]-r['initial_stored'][k] for k in r['final_stored']}; packs=[p for p in samples if p['tab']=='Pack']; stores=[p for p in samples if p['tab']=='Storage']; cross=[(a,b) for a,b in zip(samples,samples[1:]) if not a['inside'] and b['inside']]; delivered=[x for x in r['events'] if x['event'].startswith('deposit_')]
assert r['ok'] and not any(r['start_cargo'].values())
checks={'normal_gameplay_camera':all(x['same_camera'] for x in samples),'empty_starting_cargo':not any(r['start_cargo'].values()),'monotonic_physics_samples':all(b['tick']==a['tick']+2 for a,b in zip(samples,samples[1:])),'no_large_position_jump':max(math.dist(a['position'],b['position']) for a,b in zip(samples,samples[1:]))<.65,'gate_crossed_inward_at_open_leaf': len(cross)==1 and all(b['gate']==gate and b['gate_open'] and b['gate_angle']>1.4 for a,b in cross),'carry_visible_before_crossing':bool(cross) and all(cross[0][0]['cargo'][k]>0 and cross[0][0]['modelled_carried'][k]>0 for k in track),'each_source_has_real_contact':all(any(x['event']==('pry_fuel' if k=='fuel' else 'impact_'+k) for x in r['events']) for k in track),'all_renewable_sources_observed_empty_and_returned_5s':all(v['empty']>=0 and v['returned']-v['empty']==300 for v in r['return_ticks'].values()),'actor_opens_pack_with_both_materials':bool(packs) and all(any(k in x['sheet'].lower() for x in packs) for k in track),'storage_sheet_shows_earned_types':bool(stores) and all(any(k in x['sheet'].lower() for x in stores) for k in track),'earned_stock_settled_in_visible_receiver_and_cargo_empty':all(delta[k]>0 and r['final_cargo'][k]==0 and samples[-1]['visible_shelf_meshes'][k]>0 for k in track) and samples[-1]['cutaway'],'correct_final_shelf_numbers':all(int(samples[-1]['shelf_labels'][k])==r['final_stored'][k]*(1 if k=='fuel' else 10) for k in track),'no_unsettled_transfers_at_end':samples[-1]['transfers']==0}
checks['ordinary_live_HUD_identifies_both_sources']=all(any(title in x['objective'] for x in samples) for title in (['Mining metal ore','Salvage fuel'] if bank else ['Chopping wood','Mining stone']))
checks['warehouse_direction_outside_and_inside']=all(any(x['inside']==inside and x['compass'].startswith('Storehouse') for x in samples) for inside in [False,True])
checks['warehouse_action_names_return_target']=any('nload at the storehouse' in x['objective'] for x in samples)
checks['no_competing_build_bearing_with_warehouse_compass']=not any(x['compass'].startswith('Storehouse') and x['objective'].lower().startswith('build ') and (x.get('objective_bearing_drawn',False) or ' m' in x['objective']) for x in samples)
if bank:
 checks['one_fuel_can_earned_received_and_shown_as_one']=delta['fuel']==1 and samples[-1]['donor_stock']==9 and any('1 fuel' in x['sheet'].lower() for x in stores)
else:
 checks['live_threat_warning_and_real_damage']=events['player_hurt']>0 and min(x['hp'] for x in samples)<max(x['hp'] for x in samples) and any(x['visible_warning'] for x in samples)
 checks['warning_and_damage_notice_together']=any(x['visible_warning'] and x['damage'] for x in samples)
 if 'music_state' in samples[0]:
  defensive=[x for x in samples if x['objective']=='Defending' and x['world_action'].get('kind')=='enemy' and x['world_action'].get('actionable')]
  checks['all_defensive_frames_have_live_warning_and_threat_music']=bool(defensive) and all(x['visible_warning'] and x['music_state']=='threat' for x in defensive)
  checks['danger_clears_after_last_enemy_and_returns_to_field']=any(x['living_wolf_count']==0 and not x['inside'] and not x['visible_warning'] and x['music_state']=='field' and x['tick']>defensive[-1]['tick'] for x in samples)
if 'focus_gather_hit_seconds' in samples[0]:
 active=[x for x in samples if x['objective'].startswith(('Chopping wood','Mining stone','Mining metal ore'))]
 checks['every_active_harvest_label_has_recent_hit_on_that_live_source']=bool(active) and all(x['focus_gather_hit_seconds']>=0 and -.0001<=x['simulation_time']-x['focus_gather_hit_seconds']<=x['game_swing_duration']+2/60+.0001 for x in active)
 checks['approach_mineral_and_confirmed_mineral_text']=all(any(x['objective']==s and x['world_action'].get('id')==sid for x in samples) for s,sid in ([('Mine metal ore',r['sources'][0]),('Mining metal ore',r['sources'][0])] if bank else [('Mine stone','starter-stone'),('Mining stone','starter-stone')]))
source_cues=[e for e in r['events'] if e['event'].startswith('impact_') or e['event']=='pry_fuel'];source_link=all(any(e.get('source_id')==sid for e in source_cues) for sid in r['sources'])
landings=Counter((x['kind'],x['destination']) for x in r.get('physical_landings',[]))
if landings:
 for k in track:
  checks['matched_'+k+'_pack_to_real_receiver']=landings[k,'carry']==landings[k,'storage']==delta[k]
if 'source_impact_timeline' in r:
 for sid,clock in r['return_ticks'].items():
  initial_hits=[x for x in r['source_impact_timeline'] if x['record'].get('source_id')==sid and x['record']['event'].startswith('impact_') and x['tick']<=clock['empty']]
  checks['three_initial_credited_contacts_'+sid]=len(initial_hits)==3
receipt={'actual_lead_landed_units':{'pack':{k:v for (k,d),v in landings.items() if d=='carry'},'warehouse':{k:v for (k,d),v in landings.items() if d=='storage'}},'checks':checks,'route':r['route'],'physical_gate_crossing':cross,'tracked_sources':r['sources'],'source_returns':r['return_ticks'],'harvest_cues_bound_to_specific_source':source_link,'source_events':source_cues,'inventory_bundle_deltas':delta,'actual_deposit_events':delivered,'events':events,'HUD_pack':list(dict.fromkeys(x['sheet'] for x in packs)),'HUD_storage':list(dict.fromkeys(x['sheet'] for x in stores)),'largest_probed_displacement_m':max(math.dist(a['position'],b['position']) for a,b in zip(samples,samples[1:])),'walked_path_m':sum(math.dist(a['position'],b['position']) for a,b in zip(samples,samples[1:])),'gameplay_seconds':(labels[-1]['tick']-labels[0]['tick'])/60,'initial_carry':r['start_cargo'],'initial_store':r['initial_stored'],'final_carry':r['final_cargo'],'final_store':r['final_stored'],'timeline_steps':[[x['tick'],x['step']] for x in labels],'trace_sha256':hashlib.sha256((q/'Route.json').read_bytes()).hexdigest()}
(q/'Route-checks.json').write_text(json.dumps(receipt,indent=2)+'\n')
print(r['route'],round(receipt['gameplay_seconds'],2),round(receipt['walked_path_m'],2),'m, failures:',[k for k,v in checks.items() if not v], 'event-specific source ID', source_link)

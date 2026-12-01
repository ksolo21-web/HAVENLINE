extends "res://tests/qa_t11_basic_placement.gd"
const SOUTH:="gate-south"
const EAST:="gate-east"

func writer(profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	var encounters=field.encounters
	var raid=encounters.raids
	var c=raid.clock
	var south:Node3D=raid.sites.gate(SOUTH)
	var east:Node3D=raid.sites.gate(EAST)
	field.actor.global_position=Vector3(2.7,0,-2.)
	var normal:Vector3=raid.sites.outside_normal(south)
	var across:Vector3=south.global_basis.x.normalized()
	verify("both native approaches can initially host an assault",raid._spawn_points(south).size()>=3 and raid._spawn_points(east).size()>=3)
	verify("warning initially names the valid south gate",c.advance(c.FIRST_WARNING_AFTER,true,true,func():return SOUTH)=="warning")
	var blockers:Array=[]
	for i in [0,1,5]:
		var lane:Vector2=raid.SPAWN_LANES[i]
		var pos:=south.global_position+normal*lane.y+across*lane.x
		encounters.serial+=1
		blockers.append(encounters._add(pos,false,encounters.serial,pos))
	var player_lane:Vector2=raid.SPAWN_LANES[3]
	field.actor.global_position=south.global_position+normal*player_lane.y+across*player_lane.x
	var obstructed:int=raid._spawn_points(south).size()
	var alternate:int=raid._spawn_points(east).size()
	verify("spawn lanes obstructed after warning while east alternative remains available",obstructed<2 and alternate>=3)
	raid.advance(c.WARNING_SECONDS)
	var blocked:=0
	for i in 120:
		raid.advance(1.0/60.)
		if c.phase=="warning" and c.seconds_left==0 and c.entrance==SOUTH and c.raids_started==0:blocked+=1
	verify("native live loop spends all 120 ticks at zero on the same entrance without launching",blocked==120 and field.events.filter(func(e):return e.event=="raid_started").is_empty())
	for wolf in blockers: encounters._remove(wolf)
	field.actor.global_position=Vector3(2.7,0,-2.)
	raid.advance(1./60.)
	var live:Array=encounters.snapshot().raid_live
	verify("clearing selected entrance starts same warned raid exactly once",c.phase=="attack" and c.entrance==SOUTH and c.raids_started==1 and live.size()==3 and field.events.filter(func(e):return e.event=="raid_started").size()==1)
	field._persist_world()
	field.flush_saves()
	verify("canonical live wave accepted by real journal",not field.persist_blocked and field.last_good.world.pack.raid_live.size()==3)
	report={"blocked":blocked,"available_south":obstructed,"available_east":alternate,"ids":live.map(func(row):return row[0]),"saved_phase":c.phase,"writer":OS.get_process_id()}
	var io:=FileAccess.open(profile.path_join("raid-warning.json"),FileAccess.WRITE)
	io.store_string(JSON.stringify(report))
	io.close()

func placement_cold(profile:String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("raid-warning.json")))
	var raid=field.encounters.raids
	var ids:Array=field.encounters.snapshot().raid_live.map(func(row):return int(row[0]))
	verify("cold process reopens original single launched roster without relaunch",not field.persist_blocked and report.writer!=OS.get_process_id() and ids==report.ids.map(func(id):return int(id)) and raid.clock.phase=="attack" and raid.clock.raids_started==1 and field.events.filter(func(e):return e.event=="raid_started").is_empty())

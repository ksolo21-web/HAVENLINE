extends RefCounted

const BASE = [
	["field_defense_tower.gd:3,20–37","one paid watchtower at (8.1,0,-2.4)","three intact physical towers with explicit own gates and separate clocks"],
	["field_defense_tower.gd:39–47","nearest outside live wolf, east-side filter, strict reach boundary","inclusive 3D muzzle-to-body reach and optional within-gate priority"],
	["field_defense_tower.gd:78–106","alignment and reload before launching, moving 13 m/s bolt with 2 s life","instant alignment and at-shot calibration; uncalibrated flight sensitivity"],
	["field_tower_art.gd:7–8,80–88","4.8 rad/s traverse and 2.8 rad/s elevation","instant return from help in the policy model"],
	["field_progression.gd:36–42","one HP per player contact, 3 HP per tower bolt, flat 1.65 s reload","expected or seeded contact fraction; 4/2 bolt proxy; banded raw and fixed 1389 ms effective L50 gap"],
	["field_raid_director.gd:4–20","26 HP gates, 34 HP tower, warning and attack phases, one selected entrance","108 HP gates, fixed intact towers, no warning time, ordered side tickets and five overdue waves"],
	["field_raid_wave.gd:7–15","three wolves, six spawn-lane offsets","synthetic approaches and ten MR50 spawns on one to three sides"],
	["field_enemy.gd:8–37","wolf HP 3/8, bite damage 2/4, native contact and timing","six MR50 unit types and first-listed site-attack schedule"],
	["field_raid_sites.gd","site conditions and paid repairs","two synthetic contacts and no repair or other assistance credited"],
	["field_guard_sightline.gd","player visibility shader","segment occlusion against design geometry"],
	["levels/data/w1_l01.json–w1_l10.json; Data/levels/world1_l11_l50.json","playable authored L1–10; L11–50 economy data","design combat milestones MR10–MR50, north opens L21"]
]

static func run(design: Dictionary) -> Array:
	var rows := BASE.duplicate()
	var path := "res://levels/data/world1_camp_catalog.json"
	if not FileAccess.file_exists(path):
		rows.append([path,"absent on the four-screen base","standalone L50 fence and tower fixture"])
		return rows
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary and parsed.has("levels"):
		for level: String in ["11","12","39","40","50"]:
			var observed := {}
			for slot: Dictionary in parsed.levels.get(level,{}).get("slots",[]):
				if slot.id in ["defense.tower_se","defense.tower_east_free"]: observed[slot.id] = slot.xz
			rows.append([path+" L"+level, observed, {
				"defense.tower_se": [11.50,12.48] if int(level)<40 else design.towers[0][3],
				"defense.tower_east_free": design.towers[1][3]}])
	return rows

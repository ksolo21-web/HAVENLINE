extends SceneTree
const Schema=preload("res://levels/level_schema.gd")
const Def=preload("res://levels/level_def.gd")
const Reg=preload("res://levels/level_registry.gd")
var failures:=0

func _initialize() -> void:
	call_deferred("run")

func check(label: String, result: bool) -> void:
	print("W1_CONTRACT ",JSON.stringify({"label":label,"passed":result}))
	if not result: failures+=1

func fixture(base: Dictionary, ordinal: int, id: String) -> Dictionary:
	var x:=base.duplicate(true)
	x.local_level=ordinal
	x.campaign_ordinal=ordinal
	x.offers=[{"id":id,"title":"QA only","bill":{"wood":1},"unlock_level":ordinal,"prerequisites":[]}]
	x.exit_requires={"paid":[id],"state":[]}
	return x

func run() -> void:
	var base:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://levels/data/w1_l10.json"))
	check("original Level 10 passes schema",Schema.validate(base).is_empty())
	var unknown:=fixture(base,11,"qa_payable")
	unknown.exit_requires.paid=["qa_not_in_any_offer"]
	check("synthetic nonexistent exit purchase passes schema",Schema.validate(unknown).is_empty())
	var def:=Def.new(unknown)
	check("paying every available offer still cannot satisfy synthetic exit",not def.exit_conditions().paid.all(func(k):return def.purchase_key(k) in def.offers()))
	var reach:=fixture(base,15,"tower_L2")
	var later:=fixture(base,25,"tower_L3")
	later.offers[0].prerequisites=["tower_L2"]
	check("valid cross-level prerequisite requires an earlier-offer catalogue",not Schema.validate(later).is_empty() and Schema.validate(later,{"tower_L2":{"wood":1}}).is_empty())
	check("scanning actual authored earlier offer retains prerequisite identity",Reg.build_offer_index([Def.new(reach),Def.new(later)]).prerequisites.tower_L3==["tower_L2"])
	var future:=fixture(base,11,"qa_wait_for_future")
	future.offers[0].unlock_level=12
	check("schema accepts a future unlock in a Level 11 row",Schema.validate(future).is_empty())
	var future_def:=Def.new(future)
	check("index rewrites explicit Level 12 unlock to Level 11",future_def.unlock_level("qa_wait_for_future")==12 and Reg.build_offer_index([future_def]).unlocks.qa_wait_for_future==11)
	var crew14:=Def.new(fixture(base,14,"survivor_recruit"))
	var crew22:=Def.new(fixture(base,22,"survivor_recruit"))
	var crew30:=Def.new(fixture(base,30,"survivor_recruit"))
	var crew38:=Def.new(fixture(base,38,"survivor_recruit"))
	var crew:Dictionary=Reg.build_offer_index([crew14,crew22,crew30,crew38]).offers
	check("four real recruit ordinals have distinct namespaced receipt keys",crew.size()==4 and crew.has_all(["world_01/14/survivor_recruit","world_01/22/survivor_recruit","world_01/30/survivor_recruit","world_01/38/survivor_recruit"]))
	print("W1_CONTRACT_RESULT ",JSON.stringify({"failures":failures}))
	quit(1 if failures else 0)

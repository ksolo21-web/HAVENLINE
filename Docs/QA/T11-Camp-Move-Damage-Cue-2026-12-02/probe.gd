extends SceneTree
const HUD=preload("res://field_layout_hud.gd")
class FakeFieldHUD:
	var safe := Rect2(12,14,516,920)
	var level_continue
	func _safe_rect() -> Rect2: return safe
	func min_touch_canvas() -> float: return 52.0
class Field:
	var field_ready:=true
	var camp_active:=true
	var persist_blocked:=false
	var reset_time:=0.0
	var opening_hud:=FakeFieldHUD.new()
	var encounters:={"raids":{"clock":{"phase":"warning"},"sites":{"raid_label":"Raid approaching"}}}
class Layout:
	const NAMES={"camp_cooker":"Cooker"}
	const COUNTER="north_counter"
	var world:=Field.new()
	var active:=false
	var preview_set:=false
	var chosen:=""
	var candidate_reason:=""
	var keyboard_layout:=false
	var pending_place:=false
	func close() -> void: active=false
	func owned(_id:String) -> bool: return false
	func reason(_id:String,_candidate:Vector2) -> String: return ""
	var candidate := Vector2.ZERO
	func _update_ghost() -> void: pass
var checks:={}
var hud: HUD
var layout:=Layout.new()
func check(label: String, ok: bool) -> void: checks[label]=ok
func _initialize() -> void: run.call_deferred()
func run() -> void:
	hud=HUD.new()
	root.add_child(hud)
	hud.install(layout)
	check("inactive starts clear",not hud.damage_cue.visible)
	hud.show_player_damage(1,29,30,true)
	check("inactive stays clear on damage",not hud.damage_cue.visible)
	layout.active=true
	hud.sync()
	hud.show_player_damage(0,30,30,true)
	check("zero damage ignored",not hud.damage_cue.visible)
	hud.show_player_damage(30,0,30,true)
	check("fatal hit leaves fall feedback ownership alone",not hud.damage_cue.visible)
	hud.show_player_damage(1,29,30,true)
	check("modal caption shows damage and health",hud.damage_cue.visible and "You took damage" in hud.damage_cue.text and "29/30" in hud.damage_cue.text)
	check("announces health without intercepting pointer",hud.damage_cue.accessibility_live==AccessibilityServer.LIVE_POLITE and hud.damage_cue.mouse_filter==Control.MOUSE_FILTER_IGNORE)
	check("one modal label coexists with raid banner",hud.raid_banner.visible and not hud.damage_cue.get_rect().intersects(hud.raid_banner.get_rect()))
	hud.show_player_damage(4,25,30,false)
	check("captions off numeric feedback",hud.damage_cue.visible and hud.damage_cue.text=="−4 HP · 25/30")
	check("subsequent hit reuses label",hud.damage_cue_left==2.2 and "Health 25 of 30" in hud.damage_cue.accessibility_name)
	layout.chosen="camp_cooker"
	layout.preview_set=true
	layout.pending_place=true
	hud.sync()
	for size:Vector2 in [Vector2(336,680),Vector2(490,780),Vector2(648,790),Vector2(890,510)]:
		layout.world.opening_hud.safe=Rect2(Vector2(12,18),size)
		hud.sync()
		var rect:=hud.damage_cue.get_rect()
		check("damage inside safe rect with raid and Place %s"%size,hud.damage_cue.visible and layout.world.opening_hud.safe.encloses(rect) and not rect.intersects(hud.raid_banner.get_rect()) and not rect.intersects(hud.place.get_rect()) and not rect.intersects(hud.tray.get_rect()) and not rect.intersects(hud.done.get_rect()) and hud.place.visible and not hud.place.disabled)
	check("feedback never disarms placement",layout.pending_place)
	hud._process(2.3)
	check("cue expires while modal stays open",not hud.damage_cue.visible and layout.active)
	hud.show_player_damage(1,24,30,true)
	layout.active=false
	hud.sync()
	check("closing clears without delayed modal replay",not hud.damage_cue.visible and hud.damage_cue_left==0.0)
	layout.active=true
	hud.sync()
	check("reopening does not replay the previous hit",not hud.damage_cue.visible)
	layout.active=false
	layout.chosen=""
	hud.sync()
	print("CAMP_MOVE_CUE ",JSON.stringify(checks))
	quit(1 if checks.values().has(false) else 0)

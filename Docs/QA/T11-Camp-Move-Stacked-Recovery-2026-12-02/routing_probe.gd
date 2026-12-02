extends SceneTree
const HUD=preload("res://field_layout_hud.gd")
const Field=preload("res://bridge.gd")
class FieldHUD extends Control:
	var level_continue
	var caption_history:Array[String]=[]
	var health:=30
	func _safe_rect()->Rect2:return Rect2(12,14,516,920)
	func min_touch_canvas()->float:return 52.
	func show_event_caption(message:String)->void:caption_history.append(message)
	func set_health(amount:int,_max:int)->void:health=amount
class Layout:
	const NAMES={}
	const COUNTER="north_counter"
	var world
	var active:=false
	var chosen:=""
	var preview_set:=false
	var candidate_reason:=""
	var overlay
	func close()->void:
		active=false
		overlay.sync()
		world.opening_hud.show()
var checks:={}
func check(key:String,ok:bool)->void:checks[key]=ok
func _initialize()->void:run.call_deferred()
func run()->void:
	var f:=Field.new()
	root.add_child(f)
	var host:=FieldHUD.new()
	root.add_child(host)
	f.opening_hud=host
	f.encounters={"raids":{"clock":{"phase":"warning"},"sites":{"raid_label":"Raid approaching"}}}
	var overlay:=HUD.new()
	root.add_child(overlay)
	var l:=Layout.new()
	l.world=f
	l.overlay=overlay
	f.camp_layout=l
	overlay.install(l)
	f._player_hit(1)
	check("ordinary hit uses only normal caption",f.player_hp==29 and host.health==29 and host.caption_history==["You took damage"] and not overlay.damage_cue.visible)
	check("normal hit single event plus audio",f.events.size()==1 and f.events.back().event=="player_hurt" and f.sound.played==["player_hurt"])
	l.active=true
	host.hide()
	overlay.sync()
	f.player_invulnerability=0.
	f._player_hit(2)
	check("muted-independent modal cue shows correct HP alongside raid",f.player_hp==27 and overlay.damage_cue.text=="You took damage · −2 HP · 27/30" and overlay.damage_cue.visible and overlay.raid_banner.visible and f.flash.color.a==0.)
	check("hidden normal HUD emits no duplicate damage caption",host.caption_history.size()==1 and not host.visible)
	check("active hit still records one event and audio request",f.events.size()==2 and f.events.back().event=="player_hurt" and f.sound.played==["player_hurt","player_hurt"])
	f._player_hit(2)
	check("invulnerability suppresses hit and extra event",f.player_hp==27 and f.events.size()==2 and f.sound.played.size()==2)
	f.player_invulnerability=0.
	f.access.values.captions=false
	f._player_hit(1)
	check("captions off still displays static numeric cue",f.player_hp==26 and overlay.damage_cue.visible and overlay.damage_cue.text=="−1 HP · 26/30")
	l.close()
	check("modal close disarms cue and keeps normal caption history",not overlay.damage_cue.visible and host.visible and host.caption_history.size()==1)
	l.active=true
	host.hide()
	overlay.sync()
	f.player_invulnerability=0.
	f.access.values.captions=true
	f._player_hit(26)
	check("fatal path sends fall not competing damage caption",f.player_hp==0 and not overlay.damage_cue.visible and host.caption_history==["You took damage","Returning to safety"] and f.events.back().event=="player_fall")
	check("fatal hit restores ordinary HUD without waiting for overlay frame",not l.active and host.visible and not overlay.damage_cue.visible)
	check("existing fatal cooldown and recovery still run",f.reset_time>0. and f.settlement_loop.cancel_count==1 and f.character_kit.rest_count==1 and f.checkpoint_count==4 and f.number_count==4)
	check("fatal path retains both audio requests",f.sound.played.slice(-2)==["player_hurt","player_fall"])
	overlay._process(.1)
	check("fatal reset closes modal and exposes recovery HUD",not l.active and host.visible and not overlay.damage_cue.visible)
	print("CAMP_MOVE_ROUTING ",JSON.stringify(checks))
	quit(1 if checks.values().has(false) else 0)

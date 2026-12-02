extends SceneTree
const Access=preload("res://field_accessibility.gd")
const Base=preload("res://base_access.gd")
const RaidNotice=preload("res://field_raid_notice.gd")
class Dock:
	func touch_height(_area:Rect2)->float: return 70.
class Host extends Control:
	var objective:=Label.new()
	var level_continue:=Button.new()
	var camp_dock:=Dock.new()
	func _safe_rect()->Rect2: return Rect2(12,14,516,920)
	func min_touch_canvas()->float: return 52.
	func _ready()->void:
		add_child(objective)
		add_child(level_continue)
		level_continue.hide()
var checks:={}
func check(k:String,v:bool)->void:checks[k]=v
func _initialize()->void: run.call_deferred()
func run()->void:
	var host:=Host.new()
	root.add_child(host)
	var raid:=RaidNotice.new()
	host.add_child(raid)
	check("base captions announced the raid start and repel",Base.CAPTIONS.has("raid_started") and Base.CAPTIONS.has("raid_repelled"))
	check("PR removes those captions in favor of notice",not Access.CAPTIONS.has("raid_started") and not Access.CAPTIONS.has("raid_repelled") and Access.EXEMPT_VISIBLE.has("raid_started") and Access.EXEMPT_VISIBLE.has("raid_repelled"))
	check("normal warning caption retained",Access.CAPTIONS.has("raid_warning"))
	raid.display("Raid · East gate in 0:01","",false)
	check("warning notice is visible",raid.notice.is_visible_in_tree())
	raid.display("Raid · East gate 26 HP","",false)
	check("attack notice is visible and updated",raid.notice.is_visible_in_tree() and raid.notice.text=="Raid · East gate 26 HP")
	check("attack notice has no live announcement flag",raid.notice.accessibility_live==AccessibilityServer.LIVE_OFF)
	raid.display("Raid repelled","",false)
	check("repelled banner is visible but not configured live",raid.notice.text=="Raid repelled" and raid.notice.is_visible_in_tree() and raid.notice.accessibility_live==AccessibilityServer.LIVE_OFF)
	host.hide()
	check("hiding the owner removes even the visible fallback",not raid.notice.is_visible_in_tree())
	print("RAID_A11Y_WITNESS ",JSON.stringify(checks))
	quit(1 if checks.values().has(false) else 0)

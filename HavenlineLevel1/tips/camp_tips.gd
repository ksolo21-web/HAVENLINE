extends Timer
## Local hints only. No inventory transactions or field checkpoints.
const FILE := "user://camp-tips.cfg"
const Aurora = preload("res://field_aurora.gd")
const Face = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
var path := FILE
var enabled := true
var seen := {}
var pending := {}
var catalog:Array
var card:Button
var dock
var remaining := 0.0
var delay := 2.0
var mode := ""

func install(host) -> void:
	dock = host
	host.add_child(self)
	reload()
	wait_time = 0.5
	timeout.connect(poll)
	start()

func reload() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path)==OK:
		enabled = cfg.get_value("tips","enabled",true)!=false
		var saved = cfg.get_value("tips","seen",{})
		if saved is Dictionary: seen = saved

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("tips","enabled",enabled)
	cfg.set_value("tips","seen",seen)
	if cfg.save(path)!=OK: push_warning("Camp tips preferences could not be saved")

func change(replay:bool) -> void:
	enabled = true if replay else not enabled
	if replay: seen.clear()
	pending.clear()
	dismiss()
	save()

func dismiss() -> void:
	if is_instance_valid(card):
		card.hide()
		card.queue_free()
	card = null
	delay = 4.0

func blocked() -> bool:
	var world = dock.world
	if not dock.tab.is_empty() or world.world_map.expanded or world.settlement_loop.completion.active(): return true
	if dock.hud.level_continue.visible or dock.hud.level_complete_panel.visible: return true
	for child in dock.get_children():
		if child is Window and child.visible: return true
	return false

func events() -> Array:
	var field = dock.world
	var clock = field.encounters.raids.clock
	var triggers := ["arrival",clock.phase]
	if not seen.has("pets") and field.pets.active_pet().is_empty() and not field.pets.owned_pets().is_empty():
		triggers.append("pet_ready")
	if not seen.has("guide"):
		var local: Dictionary = field.inventory.world_state.get("missions",{}).get("local",{})
		if not local.get("discoveries",{}).is_empty(): triggers.append("discovery")
	if field.inventory.complete("watchtower"): triggers.append("watchtower")
	if not field.settlement_loop.conveyors.blocked_lane.is_empty(): triggers.append("blocked")
	for site in clock.condition:
		if clock.hp(site)<clock.MAX_HP.get(site,0):
			triggers.append("damage")
			break
	return triggers

# A future provider may call observe with new trigger names, without a pet dependency.
func observe(level:int,triggers:Array) -> void:
	if not enabled or level<3 or level>10: return
	if catalog.is_empty():
		catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/tips/w1_camp_tips.json")).tips
	for tip in catalog:
		var expired: bool = tip.trigger in ["warning","pet_ready","discovery"] and tip.trigger not in triggers
		if level<tip.start or level>tip.end or tip.id in seen or expired:
			pending.erase(tip.id)
		elif tip.trigger in triggers:
			pending[tip.id] = tip

func next_tip(phase:String) -> Dictionary:
	var choice := {}
	for tip in pending.values():
		if phase!="quiet" and not (phase=="warning" and tip.trigger=="warning"): continue
		if choice.is_empty() or tip.priority>choice.priority: choice = tip
	return choice

func poll() -> void:
	var world = dock.world
	if not world.field_ready or world.closing: return
	var level:int = world.inventory.settlement.level
	if not enabled or level<3 or level>10 or not world.tutorial.finished():
		if card: dismiss()
		return
	var phase:String = world.encounters.raids.clock.phase
	observe(level,events())
	var modal := blocked()
	if card:
		remaining -= wait_time
		if remaining<=0 or modal or phase!=card.get_meta("phase") or mode!=world.access.appearance or not position_card():
			dismiss()
		else: return
	delay -= wait_time
	if modal or (delay>0 and phase!="warning"): return
	var tip := next_tip(phase)
	if not tip.is_empty(): present(tip,phase)

func present(tip:Dictionary,phase:String) -> void:
	if card or not enabled or seen.has(tip.id): return
	card = Button.new()
	card.name = "CampTip"
	card.set_meta("phase",phase)
	card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.text = tip.title+"   ·   Tap to dismiss\n"+tip.text
	card.add_theme_font_override("font",Face)
	var points := 22 if dock.world.access.values.large_ui else 20
	card.set_meta(&"owns_font_scale", true)
	card.add_theme_font_size_override("font_size",roundi(points * dock.hud.applied_font_scale))
	mode = dock.world.access.appearance
	Aurora.button(card,dock.colors)
	card.focus_mode = Control.FOCUS_ALL
	card.pressed.connect(dismiss)
	dock.add_child(card)
	if not position_card():
		dismiss()
		return
	remaining = 12.0
	seen[tip.id] = true
	pending.erase(tip.id)
	save()

func position_card() -> bool:
	var hud = dock.hud
	var area:Rect2 = hud.dock_pane(hud._safe_rect()).grow(-8)
	area.size.y -= dock.touch_height(area)+10
	var obstacles:Array[Rect2] = []
	var notice = dock.world.encounters.raids.sites.notice
	for obj in [hud.plate,hud.objective,hud.event_caption,hud.threat_chip,hud.damage_text,notice.panel if notice else null,notice.repair if notice else null,dock.pack_button,dock.nav,dock.build,hud.get_node_or_null("HomeCompass")]:
		if obj is Control and obj.is_visible_in_tree(): obstacles.append(obj.get_global_rect().grow(6))
	var stick = hud.thumbstick
	var radius:float = stick.EDGE_MARGIN*stick.scale.x+8
	obstacles.append(Rect2(stick.position-Vector2.ONE*radius,Vector2.ONE*radius*2))
	var width := minf(380,area.size.x-4)
	card.custom_minimum_size = Vector2(width,hud.min_touch_canvas())
	card.size.x = width
	var font:Font = card.get_theme_font("font")
	var points := card.get_theme_font_size("font_size")
	var height := maxf(hud.min_touch_canvas(),font.get_multiline_string_size(card.text,HORIZONTAL_ALIGNMENT_CENTER,width-24,points,-1,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND).y+22)
	card.size = Vector2(width,height)
	for y in range(floori(area.end.y-card.size.y),ceili(area.position.y),-8):
		for x in [area.get_center().x-width/2,area.position.x+1,area.end.x-width-1]:
			card.position = Vector2(x,y)
			var rect := card.get_global_rect()
			if area.encloses(rect) and not obstacles.any(func(other):return rect.intersects(other)): return true
	return false

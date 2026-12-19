extends Node
## Autoload survives field changes. The watchdog only sees monotonic time
## and a locked numeric snapshot. It never reads the scene or save files.
const Session := preload("res://diagnostics/session_log.gd")
var journal := Session.new()
var enabled := false
var paused := false
var focused := true
var last := {}
var quality := "Standard"
var exit_reason := "Unavailable on this build"
var copied := false
var poll := 0.0
var last_menu := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	start("user://diagnostics")

func start(path:String) -> void:
	enabled = journal.begin(path)
	set_process(enabled)
	if not enabled: return
	OS.add_logger(journal)
	get_tree().scene_changed.connect(_scene)
	_read_exit.call_deferred()

func _scene() -> void:
	last.clear()
	journal.event("field")
	_sample()

func _sample() -> void:
	var field = get_tree().current_scene
	if not field: field = get_tree().root.get_node_or_null("HavenlineFieldOpening")
	if not is_instance_valid(field) or field.scene_file_path!="res://field_opening.tscn" or not field.field_ready: return
	var menu: String = field.opening_hud.camp_dock.tab
	if menu!=last_menu and not menu.is_empty(): journal.event("menu")
	last_menu = menu
	var count: int = field.inventory.build_order.size()
	var level: int = field.inventory.settlement.level
	var raid: bool = field.encounters.raids.clock.phase=="attack"
	var complete: bool = field.settlement_loop.completion.active()
	if level!=last.get("level"): journal.event("level",level)
	if count>last.get("count",count): journal.event("purchase")
	if raid!=last.get("raid",false): journal.event("raid started" if raid else "raid ended")
	if complete and not last.get("complete",false): journal.event("level complete")
	if field.persist_blocked and not last.get("blocked",false): journal.event("save failed")
	if field.field_save.revision!=last.get("revision",field.field_save.revision): journal.event("save")
	last = {"level":level,"count":count,"raid":raid,"complete":complete,"blocked":field.persist_blocked,"revision":field.field_save.revision}
	var setting: String = field.opening_hud.graphics_profile
	if setting in ["Ultra","High","Standard","Low"]: quality = setting

func _process(delta:float) -> void:
	journal.beat(Time.get_ticks_msec())
	poll += delta
	if poll>=0.25:
		poll = 0
		_sample()

func _notification(what:int) -> void:
	if not enabled: return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_WM_WINDOW_FOCUS_IN: focused = true
		NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT: focused = false
		NOTIFICATION_APPLICATION_RESUMED: paused = false
		NOTIFICATION_APPLICATION_PAUSED: paused = true
		_: return
	journal.foreground(focused and not paused)

func _exit_tree() -> void:
	if enabled:
		get_tree().scene_changed.disconnect(_scene)
		enabled = false
		OS.remove_logger(journal)
		journal.close()

func _read_exit() -> void:
	if not OS.has_feature("havenline_window_metrics") or not Engine.has_singleton("AndroidRuntime"): return
	var bridge = Engine.get_singleton("JavaClassWrapper").wrap("com.godot.game.HavenlineWindow")
	if bridge:
		exit_reason = bridge.previousExit(Engine.get_singleton("AndroidRuntime").getActivity())

func summary() -> String:
	if copied: return "Copied. Paste it into a message to share."
	if not enabled: return "No report available on this device."
	var state := journal.snapshot()
	return "%s\n%d errors or warnings · %d hitches\nCopy to share. Nothing is sent." % [
		"Last session interrupted" if journal.interrupted else "No interrupted session detected",
		state.errors.size(),state.hitches]

func report() -> String:
	var model := OS.get_model_name() if OS.get_name()=="Android" else "Desktop"
	var screen := "window"
	if model.length()>40 or "@" in model or "." in model or "\n" in model: model = "Android"
	if model.to_upper().begins_with("SM-F9"):
		var size := DisplayServer.screen_get_size()
		screen = "cover" if maxi(size.x,size.y)>1.5*mini(size.x,size.y) else "inner"
	var commit := str(ProjectSettings.get_setting("havenline/build/commit","dev"))
	var date := str(ProjectSettings.get_setting("havenline/build/date",""))
	if commit.length()!=7 or not commit.is_valid_hex_number(false): commit = "dev"
	if date.length()!=10 or not date.replace("-","").is_valid_int(): date = "local"
	var lines := PackedStringArray(["Havenline %s · %s"%[commit,date],
		"%s · %s %d · %s · %s"%[model,OS.get_name(),int(OS.get_version().get_slice(".",0)),screen,quality],
		"Previous session: "+("interrupted (cause unknown)" if journal.interrupted else "no outstanding marker"),
		"Android exit: "+exit_reason])
	if not journal.previous.is_empty():
		lines.append("Last interrupted session")
		lines.append(journal.describe(journal.previous))
	lines.append("This session")
	lines.append(journal.describe(journal.snapshot()))
	return "\n".join(lines)

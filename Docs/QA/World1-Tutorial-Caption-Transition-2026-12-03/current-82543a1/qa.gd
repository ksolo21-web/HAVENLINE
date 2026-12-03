extends SceneTree
class Host:
	var opening_hud
	var access := {"values":{"captions":true}}

func _initialize() -> void:
	call_deferred("run")

func record(label: String, actual: bool, expected: bool) -> int:
	print(JSON.stringify({"label":label,"actual":actual,"expected":expected,"matched":actual==expected}))
	return 0 if actual==expected else 1

func run() -> void:
	var here:String=get_script().resource_path.get_base_dir()
	var fixed:bool="--fixed-caption" in OS.get_cmdline_user_args()
	var hud=load(here.path_join("exact_hud.gd")).new()
	var tut=load(here.path_join("candidate_tutorial.gd" if fixed else "exact_tutorial.gd")).new()
	var host:=Host.new()
	host.opening_hud=hud
	tut.world=host
	root.add_child(hud)
	await process_frame
	tut._present("center_hearth")
	hud.show_event_caption("Purchase complete")
	var purchase_timer:Tween=hud.caption_timer
	var fail:=0
	fail+=record("purchase initially visible and live",hud.event_caption.visible and hud.event_caption.accessibility_live==AccessibilityServer.LIVE_POLITE,true)
	tut._present("expansion_1")
	fail+=record("new expansion tip is visible in its own live label",hud.tutorial_prompt.visible and hud.tutorial_prompt.text=="Pay the camp expansion pad." and hud.tutorial_prompt.accessibility_live==AccessibilityServer.LIVE_POLITE,true)
	fail+=record("event text survives the tip",hud.event_caption.text=="Purchase complete",fixed)
	fail+=record("event remains in a live region",hud.event_caption.accessibility_live==AccessibilityServer.LIVE_POLITE,fixed)
	fail+=record("purchase keeps its original running timer",hud.caption_timer==purchase_timer and purchase_timer.is_running(),fixed)
	fail+=record("tip does not occupy or hide objective header",not hud.caption_in_header and hud.objective_caption.visible,fixed)
	await create_timer(2.3).timeout
	fail+=record("event disappears but tip remains",not hud.event_caption.visible and hud.tutorial_prompt.visible,true)
	host.access.values.captions=false
	tut._present("expansion_1")
	fail+=record("caption toggle off immediately disables unchanged tip live region",hud.tutorial_prompt.visible and hud.tutorial_prompt.accessibility_live==AccessibilityServer.LIVE_OFF,fixed)
	tut._present("storage_wood")
	fail+=record("next tip remains visual and silent while captions are off",hud.tutorial_prompt.visible and hud.tutorial_prompt.accessibility_live==AccessibilityServer.LIVE_OFF,true)
	host.access.values.captions=true
	tut._present("storage_wood")
	fail+=record("caption toggle on immediately enables unchanged tip live region",hud.tutorial_prompt.visible and hud.tutorial_prompt.accessibility_live==AccessibilityServer.LIVE_POLITE,fixed)
	print("CAPTION_RESULT ",JSON.stringify({"candidate":fixed,"mismatches":fail}))
	for orphan in [hud.quality_help, hud.display_mark]:
		if orphan.get_parent()==null: orphan.free()
	tut.marker.free()
	tut.free()
	hud.queue_free()
	await process_frame
	quit(1 if fail else 0)

"""Run the asset-free Camp Move regression from this checkout (Godot 4 on PATH).

Extracts the production gesture, confirmation and OS interruption methods.
Only geometry, save, and HUD collaborators are stubs; not a device test.
The lifecycle control intentionally removes only the Camp Move clear hook.
Run: python3 tools/havenline/level1/check_camp_move_release.py
"""
from pathlib import Path
import os
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[3]
GAME = ROOT / "HavenlineLevel1"

def method(source, name):
    match = re.search(r"^func " + re.escape(name) + r"\([^\n]+\n(?:(?:\t[^\n]*)?\n)*", source, re.M)
    if not match:
        raise RuntimeError(f"Missing Camp Move regression seam: {name}")
    return match.group()

LAYOUT_FIXTURE = r"""extends Node3D
const COUNTER := "counter"
var overlay
var world
var ghost := Node3D.new()
var pointer := -2
var active := true
var dragging := false
var on_button := false
var keyboard_layout := false
var preview_set := true
var candidate_reason := ""
var candidate := Vector2(3,3)
var chosen := "cooker"
var start_pointer := Vector2.ZERO
var placements := 0
func _ready() -> void:
	add_child(ghost)
	add_child(map_camera)
func center(_id: String) -> Vector2: return Vector2.ONE
func _update_ghost() -> void: pass
func _preview_position(_pos: Vector2) -> void: pass
func _cycle_building(_forward: bool) -> void: pass
func close() -> void: pass
func open() -> void: pass
func preview(_point: Vector2) -> void: pass
func select(_point: Vector2) -> void: pass
func reason(_id: String, _pos: Vector2) -> String: return ""
func relocate(_id: String, _pos: Vector2) -> bool:
	placements += 1
	return true
var overview_pan_limit := Vector2.ZERO
var overview_pan := Vector2.ZERO
var map_camera := Camera3D.new()
func _fit_map() -> void: pass
var pending_place := false
"""

OPENING_FIXTURE = r"""extends Node3D
var field_ready := true
var closing := false
var world_map
var access := {"appearance":"System"}
var settlement_loop := {"finger":-1}
var snow_truck := {"held_buttons":[]}
var opening_hud := {"camp_dock":{"finger":-2}}
var camp_layout
var encounters := {"raids":{"sites":{"notice":null}}}
func clear_touch() -> void: pass
func _refresh_appearance() -> void: pass
func _persist_world() -> void: pass
func flush_saves() -> void: pass
"""

GESTURE_CHECKS = r"""extends SceneTree
const Candidate := preload("res://layout_166_candidate.gd")
class Overlay:
	var place := Button.new()
	var done := Button.new()
	var back := Button.new()
	func sync() -> void: pass
var checks := 0
var fails := 0
func verify(ok: bool, label: String) -> void:
	checks += 1
	fails += 0 if ok else 1
	print(("PASS " if ok else "FAIL ") + label)
func touch(l, index: int, pressed: bool, at: Vector2, canceled := false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = pressed
	e.position = at
	e.canceled = canceled
	l.handle_input(e)
func enter(l) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_ENTER
	e.pressed = true
	l.handle_input(e)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var l := Candidate.new()
	root.add_child(l)
	var overlay := Overlay.new()
	l.overlay = overlay
	for key in ["place","done","back"]:
		l.add_child(overlay[key])
		overlay[key].position = Vector2(50,50) if key=="place" else Vector2.ZERO
		overlay[key].size = Vector2(130,40)
	var p := overlay.place.get_global_rect().get_center()
	touch(l,4,true,p)
	verify(l.pending_place and l.placements==0, "press only arms")
	touch(l,2,false,p)
	verify(l.pending_place and l.placements==0, "wrong pointer cannot disarm or commit")
	enter(l)
	verify(l.pending_place and l.placements==0, "Enter cannot bypass active touch")
	touch(l,4,false,Vector2(1,1))
	verify(not l.pending_place and l.placements==0, "release outside cancels")
	touch(l,4,true,p)
	touch(l,4,false,p,true)
	touch(l,4,false,p)
	verify(not l.pending_place and l.placements==0, "cancel leaves stale release inert")
	touch(l,4,true,p)
	overlay.place.disabled = true
	touch(l,4,false,p)
	verify(not l.pending_place and l.placements==0, "disabled during gesture cannot commit")
	touch(l,4,true,p)
	overlay.place.disabled = false
	touch(l,4,false,p)
	verify(not l.pending_place and l.placements==0, "enabled after initial disabled press needs a fresh press")
	touch(l,4,true,p)
	overlay.place.hide()
	touch(l,4,false,p)
	verify(not l.pending_place and l.placements==0, "hidden during gesture cannot commit")
	overlay.place.show()
	touch(l,4,true,p)
	touch(l,4,false,p)
	touch(l,4,false,p)
	verify(not l.pending_place and not l.preview_set and l.placements==1, "valid matching release commits once")
	l.preview_set=true
	l.chosen="cooker"
	enter(l)
	verify(l.placements==2 and not l.preview_set, "keyboard still commits when touch idle")
	l.free()
	print("%d/%d passed" % [checks-fails,checks])
	quit(1 if fails else 0)
"""

INTERRUPTION_CHECKS = r"""extends SceneTree
const Patched := preload("res://opening_166_interruption_candidate.gd")
const Original := preload("res://opening_166_unmodified.gd")
const Layout := preload("res://layout_166_candidate.gd")
class Overlay:
	var place := Button.new()
	var back := Button.new()
	var done := Button.new()
	func sync() -> void: pass
var n := 0
var errors := 0
func check(ok: bool, label: String) -> void:
	n += 1
	errors += 0 if ok else 1
	print(("PASS " if ok else "FAIL ") + label)
func start() -> void: run.call_deferred()
func _initialize() -> void: start()
func touch(layout, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 12
	e.position = pos
	e.pressed = pressed
	layout.handle_input(e)
func run() -> void:
	for shell in [Patched,Original]:
		var patched: bool = shell == Patched
		for scenario in ["pause","app focus out","window focus out","resize within both hitboxes"]:
			var v := SubViewport.new()
			v.size = Vector2i(640,360)
			root.add_child(v)
			var f: Node3D = shell.new()
			v.add_child(f)
			var l := Layout.new()
			f.add_child(l)
			f.camp_layout = l
			l.world = f
			l.overlay = Overlay.new()
			for name_ in ["place","back","done"]:
				l.add_child(l.overlay[name_])
				l.overlay[name_].position = Vector2(20,20) if name_=="place" else Vector2.ZERO
				l.overlay[name_].size = Vector2(130,40) if name_=="place" else Vector2(1,1)
			f.wire_resize()
			v.size_changed.connect(func(): l.overlay.place.position.x += 15.0)
			var p: Vector2 = l.overlay.place.get_global_rect().get_center()
			var case: String = ("candidate " if patched else "control ") + scenario
			touch(l,p,true)
			check(l.pending_place and l.placements==0,case+" starts armed")
			match scenario:
				"pause": f.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
				"app focus out": f.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
				"window focus out": f.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
				_: v.size = Vector2i(450,900)
			if scenario.begins_with("resize"):
				await process_frame
				check(v.size==Vector2i(450,900) and l.overlay.place.get_global_rect().has_point(p),case+" still intersects old release")
			check(l.pending_place != patched and l.preview_set,case+" touch ownership and preview state")
			touch(l,p,false)
			check(l.placements == (0 if patched else 1),case+" stale release")
			if patched:
				var q: Vector2 = l.overlay.place.get_global_rect().get_center()
				touch(l,q,true)
				touch(l,q,false)
				touch(l,q,false)
				check(l.placements==1,case+" fresh release commits once")
			l.world = null
			v.free()
	print("%d/%d passed" % [n-errors,n])
	quit(1 if errors else 0)
"""

def main():
    layout = (GAME / "field_camp_layout.gd").read_text(encoding="utf-8")
    opening = (GAME / "field_opening.gd").read_text(encoding="utf-8")
    field_methods = method(opening, "_notification") + method(opening, "_release_field_gestures")
    hook = "\tif is_instance_valid(camp_layout): camp_layout.cancel_gesture()\n"
    resize = "get_viewport().size_changed.connect(_release_field_gestures)"
    if field_methods.count(hook) != 1 or opening.count(resize) != 1:
        raise RuntimeError("Camp Move cancellation or resize connection missing")
    if not re.search(r"^var pending_place := false(?: *#.*)?$", layout, re.M):
        raise RuntimeError("Camp Move release state missing")

    with tempfile.TemporaryDirectory(prefix="camp-move-regression-") as tmp:
        work = Path(tmp)
        files = {
            "project.godot": '[application]\nconfig/name="Camp Move Regression"\n',
            "layout_166_candidate.gd": LAYOUT_FIXTURE + "".join(
                method(layout, name) for name in ("confirm", "cancel_gesture", "handle_input")
            ),
            "opening_166_interruption_candidate.gd": OPENING_FIXTURE
                + "func wire_resize() -> void:\n\t" + resize + "\n\n" + field_methods,
            "opening_166_unmodified.gd": OPENING_FIXTURE
                + "func wire_resize() -> void:\n\t" + resize + "\n\n"
                + field_methods.replace(hook, ""),
            "qa_gesture.gd": GESTURE_CHECKS,
            "qa_interruptions.gd": INTERRUPTION_CHECKS,
        }
        for filename, content in files.items():
            (work / filename).write_text(content, encoding="utf-8")
        env = os.environ.copy()
        for name in ("DATA", "CONFIG", "CACHE"):
            directory = work / name.lower()
            directory.mkdir()
            env[f"XDG_{name}_HOME"] = str(directory)
        for script, expected in (("qa_gesture.gd", 10), ("qa_interruptions.gd", 30)):
            run = subprocess.run(
                [os.environ.get("GODOT_BIN", "godot"), "--headless", "--path", tmp, "--script", script],
                env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                timeout=30, check=False,
            )
            print(run.stdout, end="")
            if (run.returncode != 0 or f"{expected}/{expected} passed" not in run.stdout.splitlines()
                    or any(line.startswith(("ERROR", "SCRIPT ERROR", "FAIL")) for line in run.stdout.splitlines())):
                raise SystemExit(f"Camp Move checks failed: {script}")
        print("40/40 Camp Move checks passed (10 release + 30 side-by-side)")

if __name__ == "__main__":
    main()

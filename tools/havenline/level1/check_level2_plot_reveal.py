"""Regression for the Level 2 plot reveal. Run with Python 3 and Godot 4.

  python3 tools/havenline/level1/check_level2_plot_reveal.py

Uses the checkout's actual landing dispatch, reveal methods and offer data.
The isolated game fixture uses synthetic ledgers and Node3D markers, not game
art, a full campaign, or an actual cold save. The control removes only the
new re-entrancy guard.
"""
import os
from pathlib import Path
import re
import subprocess
import tempfile

GAME = Path(__file__).resolve().parents[3] / "HavenlineLevel1"

def method(source, name):
    pattern = r"^(?:static )?func " + re.escape(name) + r"\([^\n]+\n(?:(?:\t[^\n]*)?\n)*"
    match = re.search(pattern, source, re.M)
    if not match:
        raise RuntimeError(f"Missing Godot source method: {name}")
    return match.group()

STATE = r"""extends Node3D
const CampCatalog = preload("res://catalog.gd")
const Carry = preload("res://carry.gd")
const MAX_HP := 100
const ORDER := "L2_project_1"
var field_ready := true
var campaign_pending := [ORDER]
var campaign_layout_level := 2
var pending_plot_extent := 0
var showing_plot := false
var persist_blocked := false
var reset_time := 0.
var player_hp := MAX_HP
var encounters := {"raids":{"clock":{"phase":"quiet"}}}
var access := {"values":{"reduced_motion":false}}
var inventory := Ledger.new()
var field_env := Env.new()
var settlement_loop := ExitState.new()
var carry := Carry.new()
var visual: Node3D
var purchase_calls := 0
var latch_cues := 0
var reveal_frames := 0

class Ledger:
	var settlement := {"level":2}
	var earned := {}
	var paid := {}
	func complete(id:String)->bool: return earned.get(id,false)

class ExitState:
	var done := false
	func ready()->bool: return done

class Env extends Node3D:
	var camp_layout_level := 1
	var packed_floor := MeshInstance3D.new()
	var locked_plots := Node3D.new()
	func _ready()->void:
		add_child(packed_floor)
		packed_floor.mesh=BoxMesh.new()
		add_child(locked_plots)
		var lock:=Label3D.new()
		lock.name="east_wing"
		locked_plots.add_child(lock)
	func south_gate_z()->float: return 0.

func _ready()->void:
	add_child(field_env)
	carry.inventory=inventory
	carry.inventory_changed.connect(_refresh_field)
	carry.purchase_completed.connect(_finish_purchase_tail)
	set_physics_process(true)

func _physics_process(_dt:float)->void: pass
func pay_order()->void:
	var row:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://l02.json")).offers[0]
	inventory.paid[ORDER]=row.bill
	for kind in inventory.paid[ORDER]: inventory.paid[ORDER][kind]=int(inventory.paid[ORDER][kind])
	inventory.earned[ORDER]=true
	carry._payment_landed("meat",ORDER)

# Exact production tail: demand extent, then refresh. All combat/art/camera
# side effects earlier in purchase handling are outside this isolated fixture.
func _finish_purchase_tail(_id:String)->void:
	purchase_calls+=1
PURCHASE_TAIL

func _event(kind:String,_pos:Vector3)->void:
	if kind=="gate_latch": latch_cues+=1
func _sync_camp_plan(_animate:bool)->void:
	var extent:=CampCatalog.extent_level(inventory)
	if field_env.camp_layout_level==extent:return
	field_env.camp_layout_level=extent
	field_env.packed_floor.mesh=BoxMesh.new()
	_rebuild_campaign_pads()
func _sync_shore_dressing()->void: pass

# This models only the native _rebuild and publish gates (field_opening.gd
# lines 1787 and 1840); it does not substitute artwork into the game.
func _rebuild_campaign_pads()->void:
	if showing_plot: return
	if pending_plot_extent!=0 or not inventory.complete(ORDER): return
	if is_instance_valid(visual): return
	var row:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://l02.json")).offers[0]
	visual=Node3D.new()
	visual.name=row.visible_piece.id
	field_env.add_child(visual)
func count_stacks()->int:
	return field_env.find_children("log_stack_storehouse","Node3D",true,false).filter(func(node):return node.is_visible_in_tree()).size()
"""

CHECKS = r"""extends SceneTree
const B := preload("res://baseline.gd")
const P := preload("res://proposed.gd")
var n:=0
var errors:=0
func check(ok:bool,label:String)->void:
	n+=1
	if not ok:errors+=1
	print(("PASS " if ok else "FAIL ")+label)
func _initialize()->void:run.call_deferred()
func wait_for_reveal()->void:
	await create_timer(1.10).timeout
func run()->void:
	for impl in [B,P]:
		var guarded:bool = impl==P
		var side: String = "guarded" if guarded else "baseline"
		var x:Node3D=impl.new()
		root.add_child(x)
		check(x.count_stacks()==0 and x.field_env.camp_layout_level==1,side+" unpaid starts outside east wing")
		x.pay_order()
		check(x.inventory.paid[x.ORDER]=={"wood":36,"stone":28,"meat":11} and x.purchase_calls==1,side+" exact final bill, same landing signals")
		check(x.showing_plot and x.field_env.camp_layout_level==1 and x.latch_cues==1,side+" lock drops before the layout moves")
		check(x.pending_plot_extent==(0 if guarded else 2),side+" completion callback "+("does not enqueue the in-flight extent" if guarded else "queues the same in-flight extent"))
		x.set_physics_process(false)
		await wait_for_reveal()
		check(not x.showing_plot and x.field_env.camp_layout_level==2,side+" reveal finishes and extent advances despite stopped physics")
		check(x.pending_plot_extent==(0 if guarded else 2) and x.count_stacks()==(1 if guarded else 0),side+" target log stack count after normal timer")
		var live_before:int=x.latch_cues
		x.step_technical_gates(1./60.)
		check(x.pending_plot_extent==0 and x.count_stacks()==1 and x.latch_cues-live_before==(0 if guarded else 1),side+" single resumed native tick")
		x._refresh_field()
		x._refresh_field()
		check(x.count_stacks()==1,side+" repeat refresh does not duplicate the visual")
		x.free()
	# Separate non-animated path remains valid.
	var fast:=P.new()
	root.add_child(fast)
	fast.access.values.reduced_motion=true
	fast.pay_order()
	check(fast.field_env.camp_layout_level==2 and not fast.showing_plot and fast.count_stacks()==1,"reduced motion still places one completed visual")
	fast.free()
	var next := P.new()
	root.add_child(next)
	next.pay_order()
	await create_timer(.4).timeout
	check(next.showing_plot and next.field_env.camp_layout_level==2,"prior extent already applied while its reveal animates")
	next.inventory.settlement.level=3
	next.inventory.earned["L3_project_1"]=true
	next._request_plot_extent()
	check(next.pending_plot_extent==0 and next.field_env.camp_layout_level==2,"request during reveal does not reenter the animation")
	await create_timer(1.55).timeout
	check(not next.showing_plot and next.pending_plot_extent==0 and next.field_env.camp_layout_level==3,"final refresh still presents a genuinely newer earned extent")
	check(next.latch_cues==2 and next.count_stacks()==1,"new extent has its own latch with no duplicate stack")
	next.free()
	print("%d/%d passed"%[n-errors,n])
	quit(1 if errors else 0)
"""

def main():
    opening = (GAME / "field_opening.gd").read_text(encoding="utf-8")
    catalog = (GAME / "field_camp_catalog.gd").read_text(encoding="utf-8")
    carry = (GAME / "field_carry.gd").read_text(encoding="utf-8")
    row = (GAME / "levels/data/w1_l02.json").read_text(encoding="utf-8")
    guard = ("\t# The reveal's final refresh reconciles any genuinely newer extent.\n"
             "\tif showing_plot: return\n")
    request = method(opening, "_request_plot_extent")
    if request.count(guard) != 1:
        raise RuntimeError("Expected guard missing from plot request")
    finish = method(opening, "_finish_purchase")
    purchase_tail = "\t_request_plot_extent()\n\t_refresh_field()"
    if not finish.rstrip().endswith(purchase_tail.lstrip("\t")):
        raise RuntimeError("Purchase callbacks changed; review the regression fixture")
    rebuild = method(opening, "_rebuild_campaign_pads")
    publish = method(opening, "publish_campaign_stage")
    refresh = method(opening, "_refresh_field")
    tick = method(opening, "step_technical_gates")
    if ("\tif showing_plot: return" not in rebuild
        or "not showing_plot and pending_plot_extent == 0: _present_paid_project" not in publish):
        raise RuntimeError("Paid art conditions changed; review the regression fixture")
    gates = (refresh[:refresh.index("\tif processors:")] + "\t_rebuild_campaign_pads()\n"
        + tick[:tick.index("\tvar helper:")])
    tail = method(opening, "_plot_presentation_safe") + method(opening, "_commit_plot_extent")
    fixture = STATE.replace("PURCHASE_TAIL", purchase_tail) + "\n" + gates
    receipts = re.search(r"^const PLOT_RECEIPTS :?= \{.*?^\}", catalog, re.M | re.S).group()
    catalog_scene = ('extends RefCounted\n' + receipts + "\n" + method(catalog, "extent_level")
        + '\nstatic func plan(_level:int)->Dictionary:\n'
        + '\treturn {"projects":{"L2_project_1":{"plot":"east_wing"}}}\n')
    carry_fixture = ('extends RefCounted\nsignal inventory_changed\nsignal unit_landed(kind:String,dest:String)\n'
        'signal purchase_completed(plot_id:String)\nconst HAND := "carry"\nconst STOCK := "storage"\nvar inventory\n')
    files = {
        "project.godot": '[application]\nconfig/name="L2 plot reveal regression"\n',
        "baseline.gd": fixture + request.replace(guard, "") + tail,
        "proposed.gd": fixture + request + tail,
        "catalog.gd": catalog_scene,
        "l02.json": row,
        "verify.gd": CHECKS,
        "carry.gd": carry_fixture + method(carry, "_payment_landed"),
    }
    with tempfile.TemporaryDirectory(prefix="l2-plot-reveal-") as tmp:
        work = Path(tmp)
        for name, content in files.items():
            (work / name).write_text(content, encoding="utf-8")
        env = os.environ.copy()
        for name in ("DATA", "CONFIG", "CACHE"):
            path = work / name.lower()
            path.mkdir()
            env[f"XDG_{name}_HOME"] = str(path)
        result = subprocess.run(
            [env.get("GODOT_BIN", "godot"), "--headless", "--path", tmp, "--script", "verify.gd"],
            env=env, capture_output=True, text=True, timeout=30, check=False,
        )
        output = result.stdout + result.stderr
        print(output, end="")
        if (result.returncode or "21/21 passed" not in output.splitlines()
                or any(line.startswith(("FAIL", "ERROR", "SCRIPT ERROR")) for line in output.splitlines())):
            raise SystemExit("Level 2 plot reveal regression failed")

if __name__ == "__main__":
    main()

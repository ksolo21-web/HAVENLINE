"""Reconcile Havenline T09 C4 typed evidence with its original immutable capture data."""
import argparse
from collections import Counter
import gzip
import hashlib
import json
from math import dist
from pathlib import Path

RUNTIME = "3083f56e7a578038b0fa2c36a3ba404a65e930dd"
GAME_TREE = "a47b0d91aa80277e4fa1c35cafd237aa2d980082"
QA = "Docs/QA/Beta-T09-Harvesting-2026-11-28/Repair-and-retest"
REPO = "https://github.com/ksolo21-web/HAVENLINE"
ROUTE_FILMS = {"south": "South-forest-to-warehouse.mp4", "east": "East-ore-to-warehouse.mp4"}
CHOICES = {"south": "Continue gathering at the quarry", "east": "Return directly to the Storehouse"}


def read(path):
    if path.suffix == ".gz":
        with gzip.open(path, "rt") as stream:
            return json.load(stream)
    return json.loads(path.read_bytes())


def identities(path):
    with path.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    blob = hashlib.sha1(f"blob {path.stat().st_size}\0".encode(), usedforsecurity=False)
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1048576), b""):
            blob.update(chunk)
    return {"bytes": path.stat().st_size, "sha256": digest, "git_blob_sha1": blob.hexdigest()}


def count(numerator, denominator, unit):
    assert isinstance(numerator, int) and isinstance(denominator, int)
    assert 0 <= numerator <= denominator
    return {"numerator": numerator, "denominator": denominator, "unit": unit}


def scoped_time(route, tick, native_frame, kept_start, fps):
    return {"route_id": route, "physics_tick_from_route_start": tick,
            "native_engine_render_frame": native_frame,
            "video_time_from_first_kept_frame": {
                "numerator": native_frame - kept_start, "denominator": fps, "unit":"second"}}


def evidence_ref(file, published=None):
    signature = identities(file)
    if published:
        entry, = [(key, blob) for key, blob in published["files"].items()
                  if key.endswith("/" + file.name)]
        path, blob = entry
        assert published["project_tree"] == GAME_TREE
        assert signature["git_blob_sha1"] == blob, file
        signature["source_at_commit"] = f"{REPO}/blob/{published['commit']}/{path}"
    return signature


def typed_route(route, evidence, chronology, published):
    directory = evidence / route
    trace_path = directory / "Every-render-interval.json.gz"
    inputs_path = directory / "Native-inputs.json"
    samples = read(trace_path)
    rows = samples["samples"]
    recorded = read(directory / "Timed-feedback.json")
    checks = read(directory / "Route-checks.json")
    raw_inputs = read(inputs_path)["events"]
    prior_inputs = read(directory / "Control-verification.json")
    identity = read(directory / "AV-and-native-originals.json")
    assert samples["route"] == recorded["route"] == checks["route"] == route
    source = identity["source"]
    assert source["commit"] == RUNTIME and source["project_tree"] == GAME_TREE
    assert source["verified"] == source["all_tracked_blobs"] == 979
    film = directory / ROUTE_FILMS[route]
    clip = evidence_ref(film, published)
    assert clip["sha256"] == identity["mp4_sha256"]
    assert identity["video_fps"] == "30/1"
    fps, hz = 30, identity["simulated_physics_hz"]
    start, end = identity["whole_native_first_kept"], identity["whole_native_end_exclusive"]
    frames = identity["contiguous_kept_frames"]
    assert fps == 30 and hz == 60 and frames == end - start
    in_movie = [r for r in rows if start <= r["movie_process"] < end]
    assert [r["movie_process"] for r in in_movie] == list(range(start, end))
    assert [r["tick"] for r in rows] == list(range(2, recorded["duration_ticks"] + 1, 2))
    assert all(r["same_camera"] for r in rows)
    position = {r["tick"]: r for r in rows}

    def first(key, observed):
        result = next((r for r in rows if observed(r)), None)
        expected = [result["tick"], result["movie_process"]] if result else None
        assert recorded[key] == expected, (route, key, recorded[key], expected)
        return result

    def time(row):
        return scoped_time(route, row["tick"], row["movie_process"], start, fps)

    def event(status, row, **extra):
        return {"status": status, "time": time(row), **extra}

    first_pickup = first("first_pickup", lambda r: r["feedback_header_visible"] and
                         r["feedback_header"].startswith("Pack +"))
    advice = first("first_combined_pickup_and_choice", lambda r: r["feedback_header_visible"] and
                   r["feedback_header"].startswith("Pack +") and r["choice_visible"])
    warning = first("first_attack_warning", lambda r: r["visible_warning"] and r["warning"] == "Wolf attacking")
    damage = first("first_damage", lambda r: r["damage"])
    partial = first("first_partial", lambda r: r["objective"].startswith("Unloading") and bool(r["landed_deltas"]))
    final = first("first_final", lambda r: r["objective"].startswith("Delivered"))
    assert [final["objective"]] == recorded["settled_receipts"]
    assert partial["deposit_flights"] > 0 and partial["transfers"] > 0
    assert final["deposit_flights"] == final["transfers"] == 0
    assert all(final["cargo"][kind] == 0 for kind in final["cargo"])
    assert final["landed_deltas"] == {k:v for k,v in checks["inventory_bundle_deltas"].items() if v}
    kinds = {k for k,v in checks["inventory_bundle_deltas"].items() if v}
    assert all(final["store"][k] - checks["initial_store"][k] == final["landed_deltas"][k] for k in kinds)
    last_outside, first_inside = checks["physical_gate_crossing"][0]
    assert last_outside["tick"] + 2 == first_inside["tick"]
    assert not last_outside["inside"] and first_inside["inside"]
    assert last_outside["gate"] == first_inside["gate"] and first_inside["gate_open"]
    assert first_inside["area_cue"] == "IN CAMP" and last_outside["cargo"] == first_inside["cargo"]

    inputs_by_pointer = Counter(r["pointer"] for r in raw_inputs)
    assert dict(inputs_by_pointer) == {int(k):v for k,v in prior_inputs["events_by_pointer"].items()}
    assert len(raw_inputs) == prior_inputs["native_events"]
    assert Counter(r["class"] for r in raw_inputs) == prior_inputs["events_by_class"]
    assert set(inputs_by_pointer) == {0, 2}
    touches = Counter()
    held = set()
    for r in raw_inputs:
        pointer = r["pointer"]
        event_class = r["class"]
        assert event_class in {"InputEventScreenTouch", "InputEventScreenDrag"}
        if event_class == "InputEventScreenDrag":
            assert pointer == 0 and pointer in held
            touches[(pointer, "drags")] += 1
        elif r["pressed"]:
            assert pointer not in held
            held.add(pointer)
            touches[(pointer, "presses")] += 1
        else:
            assert pointer in held
            held.remove(pointer)
            touches[(pointer, "releases")] += 1
    assert not held
    assert touches[(2,"presses")] == touches[(2,"releases")] == len(prior_inputs["menu_operations"])
    assert all(r["menu_at_down"] in {"","Pack","Storage"} and r["menu_at_up"] in {"","Pack","Storage"}
               and r["menu_at_down"] != r["menu_at_up"] for r in prior_inputs["menu_operations"])
    assert first_pickup["tick"] < advice["tick"]
    inputs_on_advice = [r for r in raw_inputs if r["local_tick"] == advice["tick"]]
    assert not inputs_on_advice
    lead_arrivals = [r for r in samples["raw_arrivals"] if r["to"] == "carry"]
    assert lead_arrivals[0]["tick"] <= first_pickup["tick"]
    prior_landing = max((r for r in lead_arrivals if r["tick"] < advice["tick"]), key=lambda r:r["tick"])
    assert prior_landing["kind"] == {"south":"wood","east":"metal"}[route]
    choice_samples = [r for r in rows if r["choice_visible"]]
    active_during_advice = [r for r in choice_samples if not r["stick_clearance"]["resting"]]
    assert choice_samples
    assert all(not r["threat"] and not r["visible_warning"] and not r["inside"] and not r["sheet"]
               for r in choice_samples)
    verified = checks["checks"]
    assert verified and all(item is True for item in verified.values())
    assert verified["pickup_feedback_follows_actual_packet_landing"]
    assert verified["dismissed_pack_offers_both_choices_while_movement_free"]
    assert verified[{"south":"player_continues_after_Pack_and_banks_second_distinct_material",
                     "east":"player_returns_directly_after_Pack_to_open_east_gate_and_receivers"}[route]]

    phaser = samples["source_impact_timeline"]
    attacks = [r for r in phaser if r["record"]["event"] == "enemy_attack"]
    harms = [r for r in phaser if r["record"]["event"] == "player_hurt"]
    attempts = []
    if route == "south":
        assert warning and damage and len(attacks) == 2 and len(harms) == 1
        assert damage["tick"] < advice["tick"]
        for key in ("Warning-through-missed-bite", "Warning-through-landed-bite"):
            case = chronology["same_wolf_two_attack_attempts"][key]
            brace = case["first_simulation_brace"]
            launch = case["simulation_launch"]
            recovery = case["first_recovery_sample"]
            hurt = case["actual_player_hurt"]
            assert brace in phaser and launch in attacks and (hurt is None or hurt in harms)
            age_ticks = launch["tick"] - brace["tick"]
            assert age_ticks == case["duration_brace_to_launch_ticks"]
            assert recovery["actor_hp"] == position[recovery["tick"]]["hp"]
            first = case["first_displayed_warning"]["tick"]
            raw_step = [r for r in raw_inputs if first <= r["local_tick"] <= recovery["tick"]]
            assert len(raw_step) == case["actual_world_joystick_event_count"]
            assert {r["pointer"] for r in raw_step} == {0}
            coords = [position[t]["position"] for t in range(first, recovery["tick"] + 1, 2)]
            assert round(sum(dist(a,b) for a,b in zip(coords,coords[1:])),4) == case["actor_travel_m"]
            assert round(dist(coords[0],coords[-1]),4) == case["actor_end_to_end_displacement_m"]
            brief = {
                "wolf_actor_id": case["wolf_actor_id"],
                "brace":scoped_time(route,brace["tick"],brace["movie_process"],start,fps),
                "launch":scoped_time(route,launch["tick"],launch["movie_process"],start,fps),
                "first_rendered_warning":time(position[first]),
                "recovery":time(position[recovery["tick"]]),
                "brace_to_launch":{"ticks":age_ticks,"ticks_per_second":hz},
                "player_health_before":position[first]["hp"],
                "player_health_after":position[recovery["tick"]]["hp"],
                "player_steering_input_events":len(raw_step),
                "player_path_m":case["actor_travel_m"],
                "player_net_displacement_m":case["actor_end_to_end_displacement_m"],
                "outcome":"landed_with_numeric_damage" if hurt else "missed_without_damage",
                "viewing_clip":case["bound_unchanged_motion_clip"]["path"],
                "viewing_clip_sha256":case["bound_unchanged_motion_clip"]["sha256"],
            }
            if hurt:
                brief["contact"] = scoped_time(route,hurt["tick"],hurt["movie_process"],start,fps)
                brief["brace_to_contact"] = {"ticks":hurt["tick"]-brace["tick"],"ticks_per_second":hz}
            attempts.append(brief)
    else:
        assert not warning and not damage and not attacks and not harms
        assert all(not r["visible_warning"] and not r["threat"] and r["living_wolf_count"] == 0 for r in rows)
    recorded_scope = [r for r in rows if r["visible_warning"]]
    actual_world_attacks = {"scope":"this route only","status":"observed" if attacks else "no_encounter_recorded",
                            "attack_event_count":len(attacks),"injury_event_count":len(harms),
                            "warning_visible": count(len(recorded_scope),len(rows),"render_interval"),
                            "first_attack_warning":event("observed",warning,visible_text=warning["warning"]) if warning
                            else {"status":"no_encounter_recorded"},
                            "first_player_injury":event("observed",damage,visible_text=damage["damage_text"],player_health=damage["hp"]) if damage
                            else {"status":"no_encounter_recorded"},
                            "ordered_attempts":attempts}

    returns = samples["return_ticks"]
    assert returns == checks["source_returns"]
    source_lifecycles = [{"source_id":source_id,
                          "depleted":time(position[item["empty"]]),
                          "reappeared":time(position[item["returned"]]),
                          "elapsed":{"ticks":item["returned"]-item["empty"],"ticks_per_second":hz}}
                         for source_id,item in returns.items()]
    assert all(r["elapsed"]["ticks"] == 5*hz for r in source_lifecycles)
    files = [trace_path, inputs_path, directory / "Timed-feedback.json", directory / "Route-checks.json"]
    return {
        "route_id":route,
        "route_camera":{"media":clip,"raster":identity["raster"],"kept_frames":frames,
                        "retained_render_interval_samples":len(rows),"frame_rate_fps":fps,
                        "physics_rate_hz":hz,"first_kept_native_frame":start,"native_end_frame_exclusive":end},
        "checks_passed":count(sum(verified.values()),len(verified),"route_check"),
        "encounters":actual_world_attacks,
        "automatic_pickup":event("observed",first_pickup,visible_receipt=first_pickup["feedback_header"],
                  first_actual_landing=scoped_time(route,lead_arrivals[0]["tick"],lead_arrivals[0]["process"],start,fps)),
        "passive_advice":event("observed",advice,caption="Gather more or store cargo",
                 optional_and_touch_through=True,first_frame_input_event_count=len(inputs_on_advice),
                 actual_landing_before_caption=scoped_time(route,prior_landing["tick"],prior_landing["process"],start,fps),
                 first_frame_player_health=advice["hp"],active_warning_on_first_frame=advice["visible_warning"],
                 active_threat_on_first_frame=advice["threat"],sampled_visible=count(len(choice_samples),len(rows),"render_interval"),
                 among_visible_with_active_stick=count(len(active_during_advice),len(choice_samples),"render_interval"),
                 among_visible_with_threat=count(sum(r["threat"] for r in choice_samples),len(choice_samples),"render_interval"),
                 among_visible_with_visible_warning=count(sum(r["visible_warning"] for r in choice_samples),len(choice_samples),"render_interval"),
                 among_visible_inside_sanctuary=count(sum(r["inside"] for r in choice_samples),len(choice_samples),"render_interval"),
                 actual_next_route_behavior=CHOICES[route]),
        "actual_inputs":{"viewport_input_events":len(raw_inputs),
            "movement_touch":{"pointer_id":0,"presses":touches[(0,"presses")],"drags":touches[(0,"drags")],
                              "releases":touches[(0,"releases")]},
            "voluntary_sheet_inspection":{"pointer_id":2,"presses":touches[(2,"presses")],
                                          "releases":touches[(2,"releases")],
                                          "sheet_transitions":prior_inputs["menu_operations"]},
            "observation_scope":"Input trace belongs to this route. The second pointer opens or dismisses optional Pack and Storage inspection; it never chooses or confirms a pickup."},
        "storage":{"open_inward_crossing":event("observed",first_inside,gate_id=first_inside["gate"],
                                      carry_bundles=first_inside["cargo"],visible_area=first_inside["area_cue"]),
                   "partial_landed":event("in_flight",partial,receipt=partial["objective"],
                                          pending_physical_flights=partial["deposit_flights"]),
                   "settled":event("all_landed",final,receipt=final["objective"],
                                   pending_physical_flights=final["deposit_flights"],
                                   deposited_logical_bundles=final["landed_deltas"]),
                   "ordinary_material_count_relation":"The visible receipt gives display units. The transfer ledger records logical bundles; fuel is one for one."},
        "renewal":source_lifecycles,
        "original_evidence":{p.name:evidence_ref(p,published) for p in files},
    }


def adaptive_typed(evidence, raw_directory, published):
    src = evidence / "Adaptive-views"
    summary = read(src / "successor-review.json")
    rows = summary["rows"]
    total = len(rows)
    assert total == summary["result"]["view_count"] == 60
    assert len(summary["unique_cases"]) == 10 and len(summary["replays"]) == 6
    raw_refs = {}
    current_views = {}
    for run in summary["replays"]:
        coverage_file = raw_directory / run / "coverage.json"
        provenance = read(raw_directory / run / "provenance.json")
        assert summary["replays"][run]["file_sha256"] == provenance["file_sha256"]
        raw = read(coverage_file)
        assert all(raw[k] == summary["replays"][run][k] for k in ("harm_tick","actual_harm_events","manifest"))
        assert len(raw["views"]) == 10 and raw["before_hp"] > raw["final_hp"]
        raw_refs[run] = identities(coverage_file)
        for view in raw["views"]:
            key = run, view["case"]
            assert key not in current_views, key
            current_views[key] = view
    assert len(current_views) == total
    per_view = []
    for row in rows:
        key = row["run"], row["device"]
        view = current_views.pop(key)
        assert row["damage_visible"] == view["damage_visible"]
        assert row["threat_visible"] == view["threat_visible"]
        assert row["damage_and_threat"] == (view["damage_visible"] and view["threat_visible"])
        assert row["compass_ink_fits"] == view["nav_text_fits"]
        assert row["mismatched_balances"] == [k for k,v in view["inventory"].items()
                                              if str(v["ledger"]) != v["text"]]
        assert row["resource_glyph_clips"] == [k for k,v in view["inventory"].items() if not v["fits"]]
        assert row["subjects_outside"] == [k for k,v in view["subjects"].items() if not v["in_safe"]]
        assert row["overlap"] == view["overlap"] and row["unsafe"] == view["offscreen"]
        strike, = [r for r in view["contact_projection"] if r["cue"] == "impact_stone"]
        w,h = view["canvas"]
        x,y = strike["xy"]
        on_view = 0 <= x < w and 0 <= y < h
        assert row["compass_over_original_rock_impact"] == strike["compass_covers"]
        per_view.append({
            "configuration":row["run"],"display":row["device"],
            "raster_px":{"width":row["pixels"][0],"height":row["pixels"][1]},
            "damage_readable":row["damage_visible"],"threat_readable":row["threat_visible"],
            "damage_and_threat_readable":row["damage_and_threat"],
            "compass_ink_fits":row["compass_ink_fits"],
            "resources_with_mismatched_balances":row["mismatched_balances"],
            "resources_with_clipped_glyphs":row["resource_glyph_clips"],
            "resources_with_icon_text_overlap":row["resource_icon_over_text"],
            "controls_outside_safe_rect":row["unsafe"],"overlapping_controls":row["overlap"],
            "subject_centers_outside_safe_rect":row["subjects_outside"],
            "quarry_impact_on_render_canvas":on_view,"quarry_impact_overlaid_by_compass":strike["compass_covers"],
            "visible_quarry_pixels":row["rock_pixels"],"visible_quarry_pixels_overlaid_by_compass":row["covered_rock_pixels"],
        })
    assert not current_views
    for key in ("damage_and_threat","damage_visible","threat_visible","compass_ink_fits"):
        assert sum(r[key] for r in rows) == summary["result"][key] == total
    for key in ("mismatched_balances","resource_glyph_clips","resource_icon_over_text","unsafe","overlap",
                "subjects_outside","compass_over_original_rock_impact"):
        assert sum(bool(r[key]) for r in rows) == summary["result"][key]
    onscreen_impact = [r for r in per_view if r["quarry_impact_on_render_canvas"]]
    visible_quarry = [r for r in per_view if r["visible_quarry_pixels"]]
    passes = sum(row["damage_and_threat"] for row in rows)
    assert len(onscreen_impact) == 54 and len(visible_quarry) == 55
    return {
        "scope":"Desktop-simulated input and seven distinct ratios across ten oriented viewports and six configurations.",
        "total_configurations":total,
        "simultaneous_warning_and_damage":{"passing_view_count":passes,
                                          "failing_view_count":total - passes,"total_view_count":total},
        "compass_text_fits":{"passing_view_count":sum(row["compass_ink_fits"] for row in rows),
                             "failing_view_count":sum(not row["compass_ink_fits"] for row in rows),"total_view_count":total},
        "views_with_any_control_overlap":count(sum(bool(r["overlap"]) for r in rows),total,"simulated_view"),
        "views_with_any_control_out_of_bounds":count(sum(bool(r["unsafe"]) for r in rows),total,"simulated_view"),
        "views_with_any_stock_label_mismatch":count(sum(bool(r["mismatched_balances"]) for r in rows),total,"simulated_view"),
        "views_with_any_resource_glyph_clip":count(sum(bool(r["resource_glyph_clips"]) for r in rows),total,"simulated_view"),
        "views_with_quarry_center_outside_safe_rect":count(sum("quarry" in r["subjects_outside"] for r in rows),total,"simulated_view"),
        "views_with_prior_registered_impact_inside_canvas":count(len(onscreen_impact),total,"simulated_view"),
        "views_with_compass_on_onscreen_prior_impact":count(sum(r["quarry_impact_overlaid_by_compass"] for r in onscreen_impact),
                                                          len(onscreen_impact),"onscreen_impact_view"),
        "views_with_visible_quarry_geometry":count(len(visible_quarry),total,"simulated_view"),
        "views_with_compass_on_visible_quarry_geometry":count(sum(bool(r["visible_quarry_pixels_overlaid_by_compass"]) for r in visible_quarry),
                                                            len(visible_quarry),"visible_quarry_view"),
        "camera_qualification":"Seven pinched combat views have the earlier quarry center outside the safe rect. Six earlier strike projections fall outside the rendered canvas. This measures camera framing during damage/Defending and is distinct from a HUD overlay on visible quarry pixels. The report measures quarry and hit HUD overlap only when geometry or an impact is actually onscreen.",
        "rows":per_view,
        "original_evidence":evidence_ref(src / "successor-review.json",published),
        "original_per_run_traces":raw_refs,
    }


def main():
    parser = argparse.ArgumentParser()
    for name in ("evidence","adaptive-raw","chronology","first-review","temporal-review","published","product","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    args = parser.parse_args()
    chronology = read(args.chronology)
    assert chronology["runtime"] == RUNTIME and chronology["project_tree"] == GAME_TREE
    original_review = {
        name: evidence_ref(path) for name,path in
        (("original_review",args.first_review),("chronological_review",args.temporal_review))
    }
    assert original_review["original_review"]["sha256"] == "c1199fd9a7271fa31662ecfb2b56c1de0d71c382f450d70180853d879c8df6e5"
    assert original_review["chronological_review"]["sha256"] == "b254ee63603efaf87c4bec85a8f87794ada1006ff4a805305ee7165a328823ab"
    gameplay_captures = {}
    for route in ROUTE_FILMS:
        publication = read(args.published / f"wolf-{route}-published.json")
        gameplay_captures[route] = typed_route(route,args.evidence,chronology,publication)
    production_nav = args.product / "field_navigation.gd"
    production_hud = args.product / "field_hud.gd"
    assert 'show_event_caption("Gather more or store cargo",CARGO_CHOICE,true)' in production_nav.read_text()
    assert "event_caption.mouse_filter=Control.MOUSE_FILTER_IGNORE" in production_hud.read_text()
    assert "event_caption=Label.new()" in production_hud.read_text()
    adaptive = adaptive_typed(args.evidence,args.adaptive_raw,read(args.published / "wolf-layout-published.json"))
    chronology_source = evidence_ref(args.chronology,read(args.published / "wolf-strike-published.json"))
    body = {
        "schema_version":1, "task_id":"T09","runtime":RUNTIME,"project_tree":GAME_TREE,
        "purpose":"Typed factual readback to preserve units, test denominators, independent route clocks and optional input semantics.",
        "routes":gameplay_captures,
        "adaptive_digital":adaptive,
        "attack_chronology_source":chronology_source,
        "passive_caption_source":{"field_navigation.gd":identities(production_nav),"field_hud.gd":identities(production_hud)},
        "preserved_independent_responses":original_review,
    }
    args.output.write_text(json.dumps(body,indent=2,ensure_ascii=False)+"\n")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Check reference-file custody, authored port data and gallery completeness.

This is an artifact verification tool. It cannot approve pixels, native geometry
or gameplay; the separate visual review is retained alongside its output.
"""
from pathlib import Path
import hashlib
import json
import math
import re
import sys
import xml.etree.ElementTree as ET
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
CHECKS = []

def check(name, passed, detail):
    CHECKS.append({"check": name, "pass": bool(passed), "evidence": detail})

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def read(name):
    return json.loads((ROOT / name).read_text())

def main():
    spec = read("PORTS.json")
    manifest = read("SELECTED_RENDER_MANIFEST.json")
    images = manifest["images"]
    required = {"oil_extractor", "refinery", "smelter", "frame_workbench", "food_counter", "storehouse"}
    check("six_selected_groups", len(images) == 6 and {r["group"] for r in images} == required,
          [r["group"] for r in images])
    for row in images:
        path = ROOT / row["file"]
        with Image.open(path) as im:
            im.verify()
        with Image.open(path) as im:
            dimensions = list(im.size)
        check("selected_image:" + row["file"], digest(path) == row["sha256"] and dimensions == row["dimensions_px"],
              {"sha256": digest(path), "dimensions_px": dimensions})
    for row in read("sources/PROVIDED_IMAGES.json"):
        path = ROOT / row["file"]
        check("provided_original:" + path.name, digest(path) == row["sha256"] and path.stat().st_size == row["bytes"],
              {"sha256": digest(path), "bytes": path.stat().st_size})
    for row in read("sources/SOURCE_IMAGES.json"):
        path = ROOT / row["local_file"]
        data = path.read_bytes()
        blob = hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()
        check("pinned_source:" + path.name, digest(path) == row["sha256"] and blob == row["git_blob"],
              {"source_commit": row["source_commit"], "git_blob": blob, "sha256": digest(path)})
    ports = spec["ports"]
    check("13_unique_ports", len(ports) == 13 and len({(p["machine_id"], p["id"]) for p in ports}) == 13,
          len(ports))
    for port in ports:
        target = 0.9 if port["kind"] == "serving_pickup" else 0.45
        coords = port["position_m"]
        check("port_height:" + port["machine_id"] + ":" + port["id"],
              math.isclose(coords["y"], target) and math.isclose(port["height_m"], target), coords)
    recipes = spec["recipes"]
    check("crude_only_refinery", recipes["refinery"]["inputs"] == ["crude"] and recipes["refinery"]["outputs"] == ["fuel"]
          and recipes["refinery"]["coal_input_allowed"] is False, recipes["refinery"])
    check("smelter_recipe_L31", recipes["smelter"]["inputs"] == {"metal": 2, "coal": 1}
          and recipes["smelter"]["outputs"] == ["steel"] and recipes["smelter"]["unlock_level"] == 31, recipes["smelter"])
    check("frame_recipe_L41", recipes["frame_workbench"]["inputs"] == ["steel", "planks", "blocks"]
          and recipes["frame_workbench"]["outputs"] == ["frame"] and recipes["frame_workbench"]["unlock_level"] == 41, recipes["frame_workbench"])
    check("food_same_counter_L14_lane", recipes["food_counter"]["same_counter"] is True
          and recipes["food_counter"]["serving_lanes"][1] == {"id": "S2", "unlock_level": 14}, recipes["food_counter"])
    d = spec["storehouse"]
    check("doorway_clearance_and_same_figure", d["after_clear_opening_m"] >= 2.1
          and math.isclose(d["before_clear_opening_m"], 1.688)
          and math.isclose(d["after_clear_opening_m"], 2.12)
          and math.isclose(d["figure_standing_height_m"], 1.9)
          and math.isclose(d["after_clear_opening_m"]-d["before_clear_opening_m"], d["lintel_raise_m"])
          and math.isclose(d["after_clear_opening_m"]-d["figure_standing_height_m"], d["after_headroom_m"]), d)
    expected_coords = sorted((p["id"], p["position_m"]["x"], p["position_m"]["y"], p["position_m"]["z"]) for p in ports)
    for name in ["GALLERY.md", "REQUIREMENTS.md"]:
        text = (ROOT / name).read_text()
        rows = []
        for line in text.splitlines():
            cols = [v.strip() for v in line.strip("|").split("|")]
            if len(cols) >= 7 and cols[1] in {"I1", "I2", "I3", "O1", "S1", "S2"}:
                rows.append((cols[1], float(cols[3]), float(cols[4]), float(cols[5])))
        check("markdown_port_agreement:" + name, sorted(rows) == expected_coords, {"port_rows": len(rows)})
        missing = []
        for target in re.findall(r"!?\[[^\]]*\]\(([^)]+)\)", text):
            if "://" in target or target.startswith("#"):
                continue
            if not (ROOT / target.split("#", 1)[0]).resolve().exists():
                missing.append(target)
        check("local_links:" + name, not missing, missing)
    svg = ET.parse(ROOT / "PORTS.svg")
    labels = " ".join(svg.getroot().itertext())
    check("coordinate_svg_labels", all(t in labels for t in ["0.45", "0.90", "1.688", "2.120", "1.90", "0.432", "0.220"]),
          {"svg_sha256": digest(ROOT / "PORTS.svg")})
    check("current_tree_has_no_rejected_full_sheets", not list((ROOT / "attempts").glob("*.png")),
          "Full rejected sheets retained only in recoverable Git history; review crops retained as evidence.")
    review = read("reviews/FINAL_STATIC_REVIEW.json")
    reviewed = {(g["file"], g["sha256"]) for g in review["groups"]}
    selected = {(g["file"], g["sha256"]) for g in images}
    scores = [v for g in review["groups"] for v in g["dimension_scores"].values()]
    mandatory = [c for g in review["groups"] for c in g["mandatory_checks"]]
    review_ok = (review["status"] == "PASS_STATIC_REFERENCE_REVIEW" and reviewed == selected
                 and review["independent_of_builder"] is True and not review["known_mandatory_defects"]
                 and all(type(s) in (int, float) and math.isfinite(s) and 9.9 <= s <= 10 for s in scores)
                 and len(mandatory) == review["mandatory_checks_required"] == review["mandatory_checks_passed"] == 66
                 and all(c["status"] == "PASS" for c in mandatory)
                 and digest(ROOT / "reviews/FINAL_STATIC_REVIEW.json") == manifest["review_sha256"])
    check("independent_review_bound_to_selected_bytes", review_ok,
          {"reviewer": review["reviewer"], "groups": len(reviewed), "checks": len(mandatory), "scores": scores,
           "review_sha256": digest(ROOT / "reviews/FINAL_STATIC_REVIEW.json")})
    evidence_records = review["raw_review_records"] + [e for g in review["groups"] for e in g["detail_evidence"]]
    check("independent_evidence_custody", all((ROOT / e["file"]).is_file() and digest(ROOT / e["file"]) == e["sha256"] for e in evidence_records),
          {"raw_records_and_detail_images": len(evidence_records)})
    check("authored_dimension_disclosure", spec["coordinate_status"] == "AUTHORED_DESIGN_TARGETS_NOT_NATIVE_MEASUREMENTS",
          spec["coordinate_status"])
    failed = [c for c in CHECKS if not c["pass"]]
    result = {"scope": "static reference artifact custody and documented design targets", "status": "PASS" if not failed else "FAIL",
              "passed": len(CHECKS)-len(failed), "required": len(CHECKS), "checks": CHECKS,
              "not_claimed": ["native mesh dimensions", "runtime transfer behavior", "collision clearance", "animation", "game release approval"]}
    (ROOT / "reviews/PACKAGE_VALIDATION.json").write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"status": result["status"], "passed": result["passed"], "required": result["required"], "failed": failed}))
    return 1 if failed else 0

if __name__ == "__main__":
    sys.exit(main())

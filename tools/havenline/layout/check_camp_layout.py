"""Check proposal geometry without loading or modifying gameplay data."""

import argparse
import hashlib
import itertools
import json
from pathlib import Path
import unittest

import shapely
from shapely import affinity
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
from shapely.strtree import STRtree


ROOT = Path(__file__).resolve().parents[3]
LEVEL_DATA = ROOT / "HavenlineLevel1/levels/data"
LAYOUT = LEVEL_DATA / "w1_camp_layout_l01_l50.json"
STATUS = "proposed, awaiting Compass"
EPSILON = 1e-8
WALK_RADIUS = 0.70
CLEARANCE = 0.30
COLLECTIONS = (
    "placements", "paid_ids", "resources", "endpoints", "paths", "ports",
    "bridges", "reservations", "yards", "court_history",
)
# Normalized content IDs from the pinned #118 source, independent of proposal geometry.
LATE_PAID_DIGEST = "fbb8da2fe7b97d531670dd20c8900813dfc40dc973796c8f0b5456104acb76d1"


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def rectangle(xz, footprint, yaw=0):
    x, z, width, depth = footprint
    local = box(x, z, x + width, z + depth)
    return affinity.translate(affinity.rotate(local, -yaw, origin=(0, 0)), *xz)


def active_paths(level):
    return {id: row for id, row in level["paths"].items()
            if row.get("active_through") is None or level["first_level"] <= row["active_through"]}


def line(row):
    return LineString(row["polyline_xz"])


def corridor(row):
    return line(row).buffer(row["width_m"] / 2, quad_segs=32, cap_style="flat")


def footprint(layout, row):
    return row["footprint_xz"] or layout["shapes"][row["shape_ref"]]["footprint_xz"]


def geometry(layout, row):
    base = rectangle(row["xz"], footprint(layout, row), row["yaw_deg"])
    if row["roof"]:
        roof = rectangle(row["xz"], row["roof"]["footprint_xz"], row["yaw_deg"])
        return base.union(roof)
    return base


def diagnostic(rule, ids, text, at=None):
    result = {"rule": rule, "ids": list(ids), "why": text}
    if at is not None:
        result["xz"] = [round(at.x, 2), round(at.y, 2)]
    return result


def bridge_checks(layout, level):
    openings = {}
    issues = []
    for id, bridge in level["bridges"].items():
        belt = level["paths"].get(bridge["belt"])
        walk = level["paths"].get(bridge["walkway"])
        footprint_polygon = box(*bridge["footprint_world_xz"])
        if not belt or not walk:
            issues.append(diagnostic("bridge_geometry", [id], "missing belt or walkway"))
            continue
        overlap = corridor(belt).intersection(corridor(walk))
        crossing = line(walk).intersection(line(belt))
        if (bridge["walking_clear_width_m"] < 1.4 or
                bridge["overhead_clearance_m"] < layout["actor"]["height_m"] or
                bridge["actor_radius_m"] < layout["actor"]["radius_m"] or
                bridge["walk_deck_y_m"] <= bridge["belt_top_y_m"] or
                bridge["belt_outer_width_m"] != belt["outer_width_m"] or
                bridge["belt_top_y_m"] != belt["deck_height_m"] or
                crossing.geom_type != "Point" or crossing.is_empty or
                not footprint_polygon.buffer(EPSILON).covers(overlap) or
                not all(not corridor(belt).covers(Point(p)) for p in (line(walk).coords[0], line(walk).coords[-1]))):
            issues.append(diagnostic("bridge_geometry", [id], "1.40 m corridor, headroom, landings or crossing footprint is unresolved", Point(bridge["xz"])))
            continue
        openings.setdefault(bridge["belt"], []).append((bridge["walkway"], footprint_polygon))
    return openings, issues


def fence_geometry(court):
    return {
        "fence/" + id: rectangle(row["xz"], row["footprint_xz"])
        for id, row in court["fence_runs"].items()
    }


def entries(row):
    return [row["xz"], *row.get("alternative_xz", [])]


def load_level(layout, number):
    snapshot = layout["levels"][str(number)]
    return {**snapshot, **{key: {id: layout[key][id] for id in snapshot[key]} for key in COLLECTIONS}}


def obstruction_geometry(layout, level, bridge_openings):
    shapes, walking, records = {}, {}, {}
    court = level["court_history"][level["active_court"]]
    for id, row in level["placements"].items():
        shapes[id] = geometry(layout, row)
        records[id] = row
        if not row["walking_obstacle"] or row.get("payment_only"):
            continue
        body = rectangle(row["xz"], footprint(layout, row), row["yaw_deg"])
        if row["roof"] and row["roof"]["minimum_height_m"] < layout["actor"]["height_m"]:
            body = shapes[id]
        if id == "storehouse":
            door = layout["storehouse_door"]
            x, z = door["center_xz"]
            half = door["clear_span_m"] / 2
            if door["clearance_height_m"] >= layout["actor"]["height_m"]:
                west, rear, east, front = body.bounds
                t = 0.15  # Forge WALL_THICKNESS
                body = unary_union([
                    box(west, rear, east, rear + t), box(west, rear, west + t, front),
                    box(east - t, rear, east, front), box(west, z - t, x - half, z),
                    box(x + half, z - t, east, z),
                ])
        if id == "snow_garage":
            # Existing vehicle bay uses wall strips and a roll-up door. The
            # short empty opening is distinct from the occupied truck hull.
            x, z = row["xz"]
            body = body.difference(box(x - 1.44, z - .80, x + 1.44, z + .52))
        walking[id] = body
    for id, fence in fence_geometry(court).items():
        shapes[id] = walking[id] = fence
        records[id] = {"kind": "fence"}
    for id, row in active_paths(level).items():
        if row["path_class"] != "belt_only":
            continue
        hull = corridor(row)
        shapes[id] = hull
        records[id] = row
        cutouts = [polygon for _, polygon in bridge_openings.get(id, [])]
        walking[id] = hull.difference(unary_union(cutouts))
    return shapes, walking, records


def connected_joint(id, row, other_id, other):
    """Permit only the relations that describe one assembly or alternate phase."""
    group = row.get("occupancy_group")
    if group is not None and group == other.get("occupancy_group"):
        return True
    if id.startswith("fence/") and other_id.startswith("fence/"):
        # Four designed corner joints. A same-side gap is always checked.
        return id.split("/")[1].split("_")[0] != other_id.split("/")[1].split("_")[0]
    return (other_id in row.get("terminal_machines", []) or id in other.get("terminal_machines", []))


def clearance_issues(shapes, records, boundary):
    ids = list(shapes)
    geometries = list(shapes.values())
    tree = STRtree(geometries)
    failures = []
    for i, shape in enumerate(geometries):
        id = ids[i]
        if not boundary.buffer(-CLEARANCE + EPSILON).covers(shape):
            failures.append(diagnostic("bounds", [id], "must stay 0.30 m inside the camp envelope", shape.centroid))
        for j in tree.query(shape, predicate="dwithin", distance=CLEARANCE):
            if j <= i or connected_joint(id, records[id], ids[j], records[ids[j]]):
                continue
            other = geometries[j]
            overlap = shape.intersection(other)
            distance = shape.distance(other)
            if overlap.area > EPSILON:
                failures.append(diagnostic("overlap", [id, ids[j]], f"{overlap.area:.2f} m² overlap", overlap.centroid))
            elif distance < CLEARANCE - EPSILON:
                failures.append(diagnostic("clearance", [id, ids[j]], f"{distance:.2f} m gap, requires 0.30 m", shape.centroid))
    return failures


def crossing_issues(level, walking, bridge_openings):
    failures = []
    for id, row in active_paths(level).items():
        if row["path_class"] == "belt_only":
            continue
        if row.get("width_m") != 1.40:
            continue
        path = corridor(row)
        for belt, belt_row in active_paths(level).items():
            if belt_row["path_class"] != "belt_only":
                continue
            accepted = [polygon for walkway, polygon in bridge_openings.get(belt, []) if id == walkway]
            conflict = path.intersection(corridor(belt_row).difference(unary_union(accepted)))
            if conflict.area > EPSILON:
                failures.append(diagnostic("unbridged_crossing", [id, belt], "belt or its 0.96 m corridor crosses a 1.40 m walking line", conflict.centroid))
    return failures


def circle_buffer(shape, margin):
    # GEOS uses chords for round buffers. Inflate by 0.25 mm and use 32
    # segments per quadrant so the polygon conservatively contains the disk.
    return shape.buffer(margin + 0.00025, quad_segs=32)


def free_floor(floor, obstacle_geometries):
    blocked = unary_union([circle_buffer(g, WALK_RADIUS) for g in obstacle_geometries])
    return floor.buffer(-WALK_RADIUS - .00025).difference(blocked)


def walking_issues(layout, level, walking, openings):
    issues = []
    required = {"hearth", layout["storehouse_door"]["id"], "door_landing"}
    for row in level["placements"].values():
        if "access_endpoint" in row:
            required.add(row["access_endpoint"])
    for row in level["resources"].values():
        if "access_endpoint" in row:
            required.add(row["access_endpoint"])
    court = level["court_history"][level["active_court"]]
    for row in court["openings"].values():
        required.add(row["access_endpoint"])
        if row["clear_span_m"] < 1.4:
            issues.append(diagnostic("walker_width", [row["access_endpoint"]], "gate has less than 1.40 m clear span", Point(row["xz"])))
    if 11 <= level["first_level"] <= 26:
        required.add("fuel_handoff")
    if level["first_level"] >= 27:
        required.update(("garage_opening", "garage_apron", "truck_apron"))
    terrain = {id: Polygon(poly) for id, poly in layout.get("terrain_obstacles", {}).items()}
    walking = {**walking, **terrain}
    floor = box(*level["travel_bounds_xz"])
    free = free_floor(floor, walking.values())
    start_point = Point(level["endpoints"]["hearth"]["xz"])
    components = [g for g in shapely.get_parts(free) if g.geom_type == "Polygon"]
    connected = next((g for g in components if g.covers(start_point)), None)
    if connected is None:
        issues.append(diagnostic("unreachable", ["hearth"], "hearth start has no 1.40 m free component", start_point))
    else:
        shapely.prepare(connected)
        for id in sorted(required):
            row = level["endpoints"][id]
            if not any(connected.covers(Point(p)) for p in entries(row)):
                issues.append(diagnostic("unreachable", [id], "no declared approach connects at 1.40 m with active belts and bridges", Point(row["xz"])))
    walk_ids = list(walking)
    obstacle_index = STRtree(list(walking.values()))
    for id, row in active_paths(level).items():
        if row["path_class"] == "belt_only" or not row.get("required_geometry"):
            continue
        route = line(row)
        truck = row["path_class"] == "truck_snow_corridor"
        width = 2.36 if truck else 1.40
        rule = "blocked_truck_polyline" if truck else "blocked_polyline"
        swept = circle_buffer(route, width / 2)
        if not floor.covers(swept):
            issues.append(diagnostic(rule, [id], "route leaves the travel envelope", route.centroid))
        for i in obstacle_index.query(swept, predicate="intersects"):
            obstacle = walk_ids[i]
            overlap = walking[obstacle].intersection(swept)
            if overlap.area > EPSILON:
                issues.append(diagnostic(rule, [id, obstacle], f"declared {width:.2f} m line intersects an obstacle", overlap.centroid))
    return issues


def content_issues(layout, level):
    number = level["first_level"]
    issues = []
    if number <= 10:
        source = read(LEVEL_DATA / f"w1_l{number:02}.json")
        expected = [offer["id"] for offer in source["offers"]]
        if expected != level["source_paid_ids"]:
            issues.append(diagnostic("source_paid_ids", [], "L1–L10 loader offers differ"))
        if number > 1:
            pending = read(LEVEL_DATA / "layout_pending.json")
            if (pending["status"] != STATUS or pending["authoritative"] or
                    set(source["pad_anchors"]) != set(expected)):
                issues.append(diagnostic("derived_anchor", [], "required anchors or proposed status missing"))
            for id, anchor in source["pad_anchors"].items():
                entry = level["paid_ids"].get(f"L{number:02}/{id}")
                pending_key = f"L{number:02}/{id}"
                proposed = pending["anchors"].get(pending_key, {})
                if (entry is None or anchor != level["placements"][entry["pad"]]["xz"] or
                        proposed != {"status": STATUS, "loader_id": id, "xz": anchor}):
                    issues.append(diagnostic("derived_anchor", [id], "pending anchor does not match its candidate pad"))
    else:
        expected = level["source_paid_ids"]
    if number == 1:
        if set(level["worksite_paid_ids"]) != {"survivor_plot", "owl_roost"}:
            issues.append(diagnostic("source_paid_ids", [], "authored L1 worksites are missing"))
        expected += level["worksite_paid_ids"]
    for id in expected:
        candidates = [row for row in layout["paid_ids"].values() if row["loader_id"] == id] if number == 1 else [level["paid_ids"].get(f"L{number:02}/{id}")]
        if len(candidates) == 0 or any(not row for row in candidates):
            issues.append(diagnostic("missing_paid_id", [id], "source loader ID absent"))
    for id, paid in level["paid_ids"].items():
        pad = level["placements"].get(paid["pad"])
        piece = level["placements"].get(paid["finished_piece"])
        if not pad or id not in pad.get("loader_steps", []) or (paid["finished_piece"] and not piece):
            issues.append(diagnostic("paid_reference", [id], "pad or finished-piece record missing"))
            continue
        if piece:
            offset = paid["pad_to_piece"]
            expected_offset = [round(b - a, 2) for a, b in zip(pad["xz"], piece["xz"])]
            if (id not in piece.get("loader_steps", []) or offset["dx_dz"] != expected_offset or
                    offset["dyaw_deg"] != round(piece["yaw_deg"] - pad["yaw_deg"], 1)):
                issues.append(diagnostic("paid_offset", [id], "pad-to-piece offset or reciprocal loader key differs"))
    for category in COLLECTIONS:
        for id, item in level[category].items():
            if item["status"] != STATUS or item["first_level"] > number:
                issues.append(diagnostic("status_or_gate", [category, id], "unexpected status or future activation"))
    if (layout["schema"] != "havenline.camp_layout.v1" or layout["status"] != STATUS or level["status"] != STATUS or
            level["record_count"] != sum(len(level[key]) for key in COLLECTIONS)):
        issues.append(diagnostic("snapshot", [], "status or record total differs"))
    for id, row in level["paths"].items():
        start = level["endpoints"].get(row["from_endpoint"])
        end = level["endpoints"].get(row["to_endpoint"])
        if (not start or not end or row["polyline_xz"][0] != start["xz"] or
                row["polyline_xz"][-1] != end["xz"]):
            issues.append(diagnostic("path_endpoint", [id], "path must start and end at its named positions"))
    return issues


def compare_levels(previous, current):
    issues = []
    for key in COLLECTIONS:
        old, new = previous[key], current[key]
        for id, record in old.items():
            if new.get(id) != record:
                issues.append(diagnostic("carry_forward", [key, id], "earlier record moved, changed or disappeared"))
        for id in new.keys() - old.keys():
            if new[id]["first_level"] != current["first_level"]:
                issues.append(diagnostic("carry_forward", [key, id], "earlier record first appeared after its recorded level"))
    if not box(*current["bounds_xz"]).covers(box(*previous["bounds_xz"])):
        issues.append(diagnostic("carry_forward", ["bounds"], "camp boundary shrank"))
    before = previous["court_history"][previous["active_court"]]["candidate_bounds_xz"]
    after = current["court_history"][current["active_court"]]["candidate_bounds_xz"]
    if not box(*after).covers(box(*before)):
        issues.append(diagnostic("carry_forward", ["court"], "fenced court shrank"))
    return issues


def validate(layout, level):
    openings, issues = bridge_checks(layout, level)
    shapes, walking, records = obstruction_geometry(layout, level, openings)
    issues += clearance_issues(shapes, records, box(*level["bounds_xz"]))
    issues += walking_issues(layout, level, walking, openings)
    issues += crossing_issues(level, walking, openings)
    issues += content_issues(layout, level)
    return issues


def level_case(number):
    def case(self):
        issues = validate(self.layout, load_level(self.layout, number))
        self.results[number] = issues
        groups = {}
        for issue in issues:
            groups.setdefault(issue["rule"], []).append(
                f'{", ".join(issue["ids"])} ({issue["why"]})')
        report = " | ".join(f'{rule} ×{len(rows)}: {"; ".join(rows[:6])}' for rule, rows in groups.items())
        if issues:
            self.fail(f"L{number:02} {report}")
    return case


class CampTests(unittest.TestCase):
    layout = None
    results = {}

    def test_consecutive_levels(self):
        pairs = itertools.pairwise(int(n) for n in self.layout["levels"])
        for first, second in pairs:
            with self.subTest(first=first, second=second):
                issues = compare_levels(load_level(self.layout, first), load_level(self.layout, second))
                self.assertEqual(issues, [])

    def test_pinned_late_paid_index(self):
        if len(self.layout["levels"]) != 50:
            return
        source = [sorted(self.layout["levels"][str(n)]["source_paid_ids"]) for n in range(11, 51)]
        digest = hashlib.sha256(json.dumps(source, separators=(",", ":")).encode()).hexdigest()
        self.assertEqual(digest, LATE_PAID_DIGEST)

    def test_negative_overlap(self):
        base = {"first": box(0, 0, 1, 1), "second": box(1.30, 0, 2.30, 1)}
        meta = {"first": {}, "second": {}}
        boundary = box(-1, -1, 4, 4)
        self.assertEqual(clearance_issues(base, meta, boundary), [])
        base["second"] = box(.99, 0, 1.99, 1)
        self.assertEqual([i["rule"] for i in clearance_issues(base, meta, boundary)], ["overlap"])

    def test_negative_gap_029(self):
        base = {"first": box(0, 0, 1, 1), "second": box(1.30, 0, 2.30, 1)}
        meta = {"first": {}, "second": {}}
        boundary = box(-1, -1, 4, 4)
        self.assertEqual(clearance_issues(base, meta, boundary), [])
        base["second"] = box(1.29, 0, 2.29, 1)
        self.assertEqual([i["rule"] for i in clearance_issues(base, meta, boundary)], ["clearance"])

    def test_negative_moved_pad(self):
        before = load_level(self.layout, 1)
        after = load_level(self.layout, 2)
        self.assertEqual(compare_levels(before, after), [])
        after["placements"]["pad/hearth"] = {**after["placements"]["pad/hearth"], "xz": [0.01, 2.40]}
        issues = compare_levels(before, after)
        self.assertEqual([(i["rule"], i["ids"][-1]) for i in issues], [("carry_forward", "pad/hearth")])

    def test_negative_belt_across_walkway(self):
        paths = {"walk": {"path_class": "walker", "width_m": 1.40, "polyline_xz": [[-2, 0], [2, 0]]}}
        self.assertEqual(crossing_issues({"paths": paths}, {}, {}), [])
        paths["belt"] = {"path_class": "belt_only", "width_m": .96, "polyline_xz": [[0, -2], [0, 2]]}
        self.assertEqual([i["rule"] for i in crossing_issues({"paths": paths}, {}, {})], ["unbridged_crossing"])
        domain = box(-3, -2, 3, 2)
        open_floor = free_floor(domain, [])
        self.assertTrue(open_floor.covers(LineString([(-2, 0), (2, 0)])))
        obstructed = free_floor(domain, [corridor(paths["belt"])])
        self.assertFalse(any(component.covers(Point(-2, 0)) and component.covers(Point(2, 0))
                             for component in shapely.get_parts(obstructed)))


for ordinal in range(1, 51):
    setattr(CampTests, f"test_L{ordinal:02}", level_case(ordinal))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--through", type=int, choices=(10, 20, 30, 40, 50), default=50)
    parser.add_argument("--chunk", type=int, choices=range(1, 6))
    parser.add_argument("--report", type=Path)
    parser.add_argument("--plots", type=Path)
    args = parser.parse_args()
    CampTests.layout = read(LAYOUT)
    CampTests.results = {}
    first = 1 if not args.chunk else args.chunk * 10 - 9
    last = args.through if not args.chunk else args.chunk * 10
    suite = unittest.TestSuite(CampTests(f"test_L{n:02}") for n in range(first, last + 1))
    for name in unittest.defaultTestLoader.getTestCaseNames(CampTests):
        if not name.startswith("test_L"):
            suite.addTest(CampTests(name))
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(CampTests.results, indent=2) + "\n", encoding="utf-8")
    if args.plots:
        from plot_camp_layout import render
        render(CampTests.layout, CampTests.results, args.plots)
    return 0 if result.wasSuccessful() else 1


if __name__ == "__main__":
    raise SystemExit(main())

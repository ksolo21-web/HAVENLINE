#!/usr/bin/env python3
"""Render the exact authored attachment targets in PORTS.json as an SVG.

No source render is altered. Machine outlines are illustrative. The chart uses
one linear scale for X/Z; the doorway comparison uses one linear height scale.
"""
from __future__ import annotations

import html
import json
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
DATA = json.loads((ROOT / "PORTS.json").read_text())
OUT = ROOT / "PORTS.svg"
PARTS: list[str] = []


def emit(value: str) -> None:
    PARTS.append(value)


def text(x, y, value, *, size=20, fill="#183047", weight=400, anchor="start"):
    emit(
        f'<text x="{x:.3f}" y="{y:.3f}" font-size="{size}" fill="{fill}" '
        f'font-weight="{weight}" text-anchor="{anchor}">{html.escape(str(value))}</text>'
    )


def line(x1, y1, x2, y2, *, stroke="#8397A8", width=1.5, extra=""):
    emit(
        f'<line x1="{x1:.3f}" y1="{y1:.3f}" x2="{x2:.3f}" y2="{y2:.3f}" '
        f'stroke="{stroke}" stroke-width="{width}" {extra}/>'
    )


def rect(x, y, w, h, *, fill="#FFFFFF", stroke="#D8E3EB", rx=12, width=1.5):
    emit(
        f'<rect x="{x:.3f}" y="{y:.3f}" width="{w:.3f}" height="{h:.3f}" '
        f'rx="{rx}" fill="{fill}" stroke="{stroke}" stroke-width="{width}"/>'
    )


def circle(x, y, radius, *, fill="#FFFFFF", stroke="#183047", width=2):
    emit(
        f'<circle cx="{x:.3f}" cy="{y:.3f}" r="{radius}" fill="{fill}" '
        f'stroke="{stroke}" stroke-width="{width}"/>'
    )


COLORS = {"input": "#007E88", "output": "#C45A00", "serving_pickup": "#7542AD"}
NAMES = {
    "oil_extractor": ("OIL EXTRACTOR", "Crude out · existing pump", 0.80, 0.62),
    "refinery": ("REFINERY", "Crude in → fuel out · no coal input", 1.05, 0.62),
    "smelter": ("SMELTER · L31", "2 metal + 1 coal → steel", 0.80, 0.72),
    "frame_workbench": ("ASSEMBLY / FRAME WORKBENCH · L41", "Steel + planks + blocks → frame", 1.20, 0.96),
    "food_counter": ("FOOD COUNTER · SAME COUNTER", "I1 shared meal inlet · L14 adds S2", 1.20, 0.70),
}


def machine_card(machine: str, ox: float, oy: float):
    title, recipe, halfx, halfz = NAMES[machine]
    emit(f'<g id="{machine}" transform="translate({ox},{oy})">')
    rect(0, 0, 850, 450)
    text(30, 43, title, size=27, weight=750)
    text(30, 76, recipe, size=22)
    line(30, 96, 820, 96, stroke="#D8E3EB")
    cx, cy, scale = 250, 252, 110
    for tick in [-1.0, -0.5, 0.0, 0.5, 1.0]:
        x, y = cx + tick * scale, cy - tick * scale
        line(x, 132, x, 372, stroke="#E8EEF3", width=1)
        line(48, y, 452, y, stroke="#E8EEF3", width=1)
    line(48, cy, 451, cy, stroke="#9EAFBD", extra='stroke-dasharray="4 5"')
    line(cx, 132, cx, 372, stroke="#9EAFBD", extra='stroke-dasharray="4 5"')
    rect(cx - halfx * scale, cy - halfz * scale, 2 * halfx * scale, 2 * halfz * scale,
         fill="#EDF3F8", stroke="#9BB1C3", rx=18)
    text(cx, cy - 8, "SCHEMATIC", size=16, fill="#6A7F91", anchor="middle")
    text(cx, cy + 15, "BODY", size=16, fill="#6A7F91", anchor="middle")
    circle(cx, cy, 3, fill="#6A7F91", stroke="#6A7F91", width=1)
    text(450, cy - 13, "+X", size=17, fill="#6A7F91", anchor="end")
    text(cx + 12, 128, "+Z · rear", size=17, fill="#6A7F91")
    text(cx, 398, "Front = −Z", size=17, fill="#6A7F91", anchor="middle")
    for tick in [-1, 0, 1]:
        text(cx + tick * scale, 379, str(tick), size=15, fill="#6A7F91", anchor="middle")
    text(50, 128, "X/Z plan · metres", size=17, fill="#6A7F91")
    line(467, 120, 467, 393, stroke="#D8E3EB")
    machine_ports = [p for p in DATA["ports"] if p["machine_id"] == machine]
    for i, port in enumerate(machine_ports):
        pos = port["position_m"]
        x, y = cx + pos["x"] * scale, cy - pos["z"] * scale
        color = COLORS[port["kind"]]
        flow = port["transfer_direction_local"]
        if flow is not None:
            dx, dy = flow[0], -flow[2]
            line(x - dx * 31, y - dy * 31, x + dx * 29, y + dy * 29,
                 stroke=color, width=3, extra=f'marker-end="url(#{port["kind"]})"')
        else:
            line(x, y + 8, x, y + 35, stroke=color, width=2,
                 extra='stroke-dasharray="3 3" marker-end="url(#serving_pickup)"')
        circle(x, y, 7, fill="#FFFFFF", stroke=color, width=3)
        text(x, y - 16, port["id"], size=19, fill=color, weight=750, anchor="middle")
        ty = 141 + i * 68
        operation = {"input": "IN", "output": "OUT", "serving_pickup": "PICKUP"}[port["kind"]]
        suffix = " · L14" if machine == "food_counter" and port["id"] == "S2" else ""
        text(492, ty, f'{port["id"]} · {port["resource"].upper()} {operation}{suffix}',
             size=21, fill=color, weight=750)
        coords = f'({pos["x"]:+.2f}, {pos["y"]:.2f}, {pos["z"]:+.2f}) m'
        text(492, ty + 26, coords, size=20)
    text(30, 427, "Dots: exact target X/Z. Table: (X, Y height, Z). Body outline is illustrative.",
         size=17, fill="#51697E")
    emit("</g>")


def doorway_card(ox, oy):
    d = DATA["storehouse"]
    emit(f'<g id="storehouse" transform="translate({ox},{oy})">')
    rect(0, 0, 850, 450)
    text(30, 43, "STOREHOUSE · CLEAR OPENING", size=27, weight=750)
    text(30, 76, "Raise lowest obstruction 0.432 m · keep the 1.90 m figure", size=22)
    line(30, 96, 820, 96, stroke="#D8E3EB")
    floor, scale = 354, 100
    for cx, height, label, color in [
        (220, d["before_clear_opening_m"], "BEFORE", "#B6423B"),
        (627, d["after_clear_opening_m"], "AFTER", "#007E88"),
    ]:
        top = floor - height * scale
        figure_top = floor - d["figure_standing_height_m"] * scale
        text(cx, 126, label, size=23, fill=color, weight=750, anchor="middle")
        rect(cx - 88, top - 15, 176, 15, fill="#1359A4", stroke="#1359A4", rx=3)
        rect(cx - 88, top, 15, floor - top, fill="#E48A18", stroke="#E48A18", rx=3)
        rect(cx + 73, top, 15, floor - top, fill="#E48A18", stroke="#E48A18", rx=3)
        line(cx - 140, floor, cx + 140, floor, stroke="#183047", width=3)
        line(cx - 115, top, cx - 115, floor, stroke=color, width=2)
        line(cx - 125, top, cx - 101, top, stroke=color, width=2)
        line(cx - 125, floor, cx - 101, floor, stroke=color, width=2)
        text(cx - 127, (top + floor) / 2, f"{height:.3f} m", size=18,
             fill=color, weight=750, anchor="end")
        line(cx - 61, figure_top, cx + 63, figure_top, stroke="#7542AD", width=2,
             extra='stroke-dasharray="4 4"')
        circle(cx, figure_top + 13, 13, fill="#E9E0F4", stroke="#7542AD", width=2)
        line(cx, figure_top + 26, cx, floor - 66, stroke="#7542AD", width=8)
        line(cx, figure_top + 49, cx - 29, floor - 91, stroke="#7542AD", width=6)
        line(cx, figure_top + 49, cx + 29, floor - 91, stroke="#7542AD", width=6)
        line(cx, floor - 66, cx - 25, floor, stroke="#7542AD", width=7)
        line(cx, floor - 66, cx + 25, floor, stroke="#7542AD", width=7)
        line(cx + 112, figure_top, cx + 112, floor, stroke="#7542AD", width=2)
        text(cx + 124, (figure_top + floor) / 2, "1.90 m", size=18, fill="#7542AD")
        caption = "0.212 m too low" if label == "BEFORE" else "0.220 m headroom"
        text(cx, 388, caption, size=21, fill=color, weight=750, anchor="middle")
    text(30, 427, "Standing envelopes only. The selected art shows ducking before and upright walking after.",
         size=17, fill="#51697E")
    emit("</g>")


emit('<svg xmlns="http://www.w3.org/2000/svg" width="1800" height="1650" viewBox="0 0 1800 1650">')
emit('<title>Havenline compact attachments — exact authored port coordinates</title>')
emit('<desc>Five machine plans plot thirteen authored target ports in metres. A sixth panel compares the 1.688 metre and 2.120 metre storehouse openings against a 1.90 metre standing envelope. No native dimensions are claimed.</desc>')
emit('<defs>')
for kind, color in COLORS.items():
    emit(f'<marker id="{kind}" markerWidth="7" markerHeight="7" refX="5" refY="3.5" orient="auto" markerUnits="strokeWidth"><path d="M0,0 L7,3.5 L0,7 Z" fill="{color}"/></marker>')
emit('</defs>')
emit('<g font-family="DejaVu Sans, Arial, sans-serif">')
rect(0, 0, 1800, 1650, fill="#F2F6F9", stroke="#F2F6F9", rx=0)
rect(0, 0, 1800, 115, fill="#0C223F", stroke="#0C223F", rx=0)
text(50, 47, "HAVENLINE · COMPACT ATTACHMENT TARGETS", size=35, fill="#FFFFFF", weight=750)
text(50, 86, "AUTHORED DESIGN COORDINATES · NOT NATIVE MEASUREMENTS · ALL POSITIONS IN METRES", size=21, fill="#DCE9F4")
for index, machine in enumerate(NAMES):
    machine_card(machine, 35 + (index % 2) * 890, 145 + (index // 2) * 475)
doorway_card(925, 1095)
text(50, 1602, "INPUT arrows point into the machine. OUTPUT arrows point out. Purple S1/S2 mark customer pickup surfaces.", size=21)
text(50, 1635, "Local origin: body centre at floor. +X right from service front · +Y up · +Z rear. Compact conveyor modules remain unchanged.", size=20, fill="#51697E")
emit('</g></svg>')
OUT.write_text("\n".join(PARTS) + "\n")
print(f"Rendered {len(DATA['ports'])} ports to {OUT.name}")

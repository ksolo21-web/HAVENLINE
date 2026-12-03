"""Render technical plan views for CI artifacts."""

import matplotlib
matplotlib.use("Agg")

import matplotlib.pyplot as plt
from matplotlib.lines import Line2D
from matplotlib.patches import Patch, Polygon as PolygonPatch
from shapely.geometry import box

from check_camp_layout import active_paths, corridor, fence_geometry, geometry, load_level, rectangle


COLORS = {"pad": "#d3912e", "piece": "#426f94", "fence": "#59656f", "belt": "#79559a",
          "resource": "#348461", "roof": "#3f669e", "route": "#488f9a", "snow": "#58a4ae",
          "boundary": "#324c5e", "failure": "#c2192e"}


def polygon(ax, geometry, color, alpha=0.8, outline=True, style="-"):
    parts = list(geometry.geoms) if hasattr(geometry, "geoms") else [geometry]
    for part in parts:
        if part.geom_type == "Polygon" and not part.is_empty:
            ax.add_patch(PolygonPatch(list(part.exterior.coords), closed=True,
                                      facecolor=color if alpha else "none",
                                      alpha=alpha or 1, edgecolor=color if outline else "none",
                                      linewidth=.85, linestyle=style))


def panel(ax, layout, level, failures, limits, detail):
    ax.set(xlim=(limits[0], limits[2]), ylim=(limits[3], limits[1]), xlabel="east +X (m)",
           ylabel="south +Z (m)", aspect="equal", facecolor="#f6f8fa")
    polygon(ax, box(*level["bounds_xz"]), COLORS["boundary"], 0, style="--")
    for row in level["yards"].values():
        polygon(ax, box(*row["bounds_xz"]), COLORS["boundary"], .10)
        if not detail:
            x, z, _, _ = row["bounds_xz"]
            ax.text(x + 1, z + 1, "L%02d–%02d" % tuple(row["level_range"]), fontsize=7)
    for row in active_paths(level).values():
        kind = row["path_class"]
        if kind == "belt_only":
            polygon(ax, corridor(row), COLORS["belt"], .30)
            ax.plot(*zip(*row["polyline_xz"]), color=COLORS["belt"], linewidth=1.1)
        elif kind == "truck_snow_corridor":
            ax.plot(*zip(*row["polyline_xz"]), color=COLORS["snow"], linewidth=.7, linestyle="-.")
        else:
            polygon(ax, corridor(row), COLORS["route" if kind == "built_path" else "snow"], .17)
            ax.plot(*zip(*row["polyline_xz"]), color=COLORS["route"], linewidth=.65, linestyle=":" if kind == "snow_corridor" else "-")
    court = level["court_history"][level["active_court"]]
    for g in fence_geometry(court).values():
        polygon(ax, g, COLORS["fence"])
    for row in court["openings"].values():
        ax.scatter(*row["xz"], s=18, marker="s", facecolors="white", edgecolors=COLORS["fence"], zorder=4)
    for id, row in level["placements"].items():
        g = geometry(layout, row)
        polygon(ax, g, COLORS[row["kind"]], .65)
        if row["roof"]:
            polygon(ax, rectangle(row["xz"], row["roof"]["footprint_xz"], row["yaw_deg"]), COLORS["roof"], 0, style=":")
        if detail and row["kind"] == "piece" and not row["footprint_status"].startswith("TBD"):
            x, z = row["xz"]
            if limits[0] < x < limits[2] and limits[1] < z < limits[3]:
                ax.annotate(id.replace("_", " "), (x, z), fontsize=5.4,
                            ha="center", va="center", color="#153449", clip_on=True)
    for row in level["bridges"].values():
        polygon(ax, box(*row["footprint_world_xz"]), COLORS["route"], 0, style=":")
    for row in level["resources"].values():
        if row.get("phase") is None:
            ax.scatter(*row["xz"], s=10, color=COLORS["resource"], zorder=5)
    positions = [row["xz"] for row in failures if "xz" in row]
    if positions:
        ax.scatter(*zip(*positions), s=27 if detail else 10, color=COLORS["failure"], marker="x", linewidth=.85, zorder=8)
    ax.grid(color="#d5dce1", linewidth=.45, alpha=.45)
    ax.set_axisbelow(True)


def render(layout, results, destination):
    destination.mkdir(parents=True, exist_ok=True)
    legend = [
        Patch(color=COLORS["pad"], label="Payment pad"), Patch(color=COLORS["piece"], label="Piece or model reservation"),
        Patch(color=COLORS["fence"], label="Fence"), Line2D([], [], color=COLORS["roof"], linestyle=":", label="Roof or eave"),
        Line2D([], [], color=COLORS["route"], label="Walker or built path"),
        Line2D([], [], color=COLORS["snow"], linestyle=":", label="Snow route"),
        Patch(color=COLORS["belt"], label="Belt corridor"), Line2D([], [], marker="o", linestyle="none", color=COLORS["resource"], label="Resource"),
        Line2D([], [], marker="x", linestyle="none", color=COLORS["failure"], label="Validation failure"),
    ]
    for n, failures in sorted(results.items()):
        level = load_level(layout, n)
        fig, axes = plt.subplots(1, 2, figsize=(13, 7), layout="constrained")
        fig.suptitle(f"Havenline World 1  •  Level {n:02}\n{level['status']}  •  {len(failures)} validation findings",
                     fontsize=15, fontweight="medium")
        axes[0].set_title("Camp and service approaches", fontsize=11)
        panel(axes[0], layout, level, failures, [-15, -14, 16, 14], True)
        axes[1].set_title("Camp, reservations and deposit routes", fontsize=11)
        limits = [*level["bounds_xz"]]
        for row in level["resources"].values():
            x, z = row["xz"]
            limits = [min(x - 7, limits[0]), min(z - 7, limits[1]), max(x + 7, limits[2]), max(z + 7, limits[3])]
        panel(axes[1], layout, level, failures, limits, False)
        fig.legend(handles=legend, loc="outside lower center", ncol=5, fontsize=8, frameon=False)
        fig.savefig(destination / f"w1-l{n:02}.png", dpi=120, facecolor="white")
        plt.close(fig)

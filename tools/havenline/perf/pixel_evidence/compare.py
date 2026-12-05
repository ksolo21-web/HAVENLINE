#!/usr/bin/env python3
"""Publish registered World 1 image triplets and exact RGB pixel counts."""

import argparse
import json
import shutil
from pathlib import Path

from PIL import Image, ImageChops

QUARRY_SIZE = (984, 1092)
WIDE_SIZE = (960, 540)
QUARRY_POSE_FIELDS = ("time", "actor", "camera", "orthographic_size", "visible_stick")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def read_json(path):
    return json.loads(path.read_text())


def revision(directory):
    return (directory / "revision.txt").read_text().strip()


def diff_images(base, head, expected_size):
    with Image.open(base) as before, Image.open(head) as after:
        require(before.size == after.size == expected_size,
                f"{head.name}: expected two unscaled {expected_size} images")
        diff = ImageChops.difference(before.convert("RGB"), after.convert("RGB"))
    red, green, blue = diff.split()
    max_channel = ImageChops.lighter(ImageChops.lighter(red, green), blue)
    total = expected_size[0] * expected_size[1]
    return diff, {
        "resolution_px": list(expected_size),
        "total_pixels": total,
        "changed_pixels": total - max_channel.histogram()[0],
        "max_channel_delta": max_channel.getextrema()[1],
    }


def publish_triplet(output, scene, base, head, size, reference, candidate):
    diff, metrics = diff_images(base, head, size)
    directory = output / scene
    directory.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(base, directory / "base.png")
    shutil.copyfile(head, directory / "head.png")
    diff.save(directory / "diff.png")
    return {"base_revision": reference, "head_revision": candidate, **metrics}


def compare_quarry(source, output, head_revision):
    base, head = source / "base", source / "head"
    reference_revision = revision(base)
    require(revision(head) == head_revision, "Quarry head differs from world-scale head")
    before, after = (read_json(side / "receipt.json") for side in (base, head))
    for receipt, expected_revision in ((before, reference_revision), (after, head_revision)):
        require(receipt["revision"] == expected_revision, "Quarry receipt revision mismatch")
        require(not receipt["failures"], f"Quarry capture failed on {expected_revision}")
        require(receipt["viewport"] == list(QUARRY_SIZE) and receipt["seed"] == 113001
                and receipt["preset"] == "Ultra", "Quarry capture settings changed")
    require(before["renderer"] == after["renderer"] and "llvmpipe" in before["renderer"].lower(),
            "Quarry captures used different renderers")
    require(before["movement_m"] == after["movement_m"], "Quarry entrance movement differed")
    captures = {}
    for scene, zoom in (("quarry-normal", 13.0), ("quarry-pinch", 6.5)):
        old, new = before["shots"][scene], after["shots"][scene]
        require(all(old[field] == new[field] for field in QUARRY_POSE_FIELDS)
                and old["orthographic_size"] == zoom, f"{scene}: actor or camera registration differed")
        captures[scene] = publish_triplet(output, scene, base / f"{scene}.png", head / f"{scene}.png",
                                          QUARRY_SIZE, reference_revision, head_revision)
    return captures, {"base": before, "head": after}


def compare_scale(source, output, base_revision, head_revision):
    base, head = source / "baseline", source / "candidate"
    require(revision(base) == base_revision and revision(head) == head_revision,
            "World-scale capture revisions differ from the PR inputs")
    before, after = (read_json(side / "scene-measurements.json") for side in (base, head))
    require(before["renderer"] == after["renderer"] and "llvmpipe" in before["renderer"].lower(),
            "World-scale captures used different renderers")
    require(before["opening_camera"] == after["opening_camera"]
            and before["camera_size"] == after["camera_size"] == 13.0,
            "World-scale camera registration differed")
    captures = {}
    for scene in ("opening", "revealed-camp"):
        captures[scene] = publish_triplet(output, scene, base / f"{scene}.png", head / f"{scene}.png",
                                          WIDE_SIZE, base_revision, head_revision)
    _, pinch = diff_images(base / "revealed-camp-pinch.png", head / "revealed-camp-pinch.png", WIDE_SIZE)
    return captures, {
        "opening_camera": after["opening_camera"],
        "renderer": after["renderer"],
        "revealed_camp_pinch": {"base_revision": base_revision, "head_revision": head_revision, **pinch},
    }


def markdown(report):
    lines = [
        "# World 1 pixel comparison", "",
        "Each directory contains the original `base.png`, original `head.png`, and an absolute RGB `diff.png`. "
        "A pixel counts once if any RGB channel differs. The maximum is an 8-bit channel delta out of 255.", "",
        "| Capture | Pixel size | Base | Head | Changed pixels | Max RGB delta |",
        "|---|---:|---|---|---:|---:|",
    ]
    for name, entry in report["captures"].items():
        width, height = entry["resolution_px"]
        lines.append(f"| [{name}]({name}/diff.png) | {width}×{height} | "
                     f"`{entry['base_revision'][:8]}` | `{entry['head_revision'][:8]}` | "
                     f"{entry['changed_pixels']} / {entry['total_pixels']:,} | {entry['max_channel_delta']}/255 |")
    pinch = report["world_scale"]["revealed_camp_pinch"]
    lines.extend([
        "",
        f"The separate wide revealed-camp pinch in the world-scale artifact changed {pinch['changed_pixels']} "
        f"pixels with a maximum RGB delta of {pinch['max_channel_delta']}/255 in this run.", "",
        "The historical nine-pixel result was the **normal quarry** sample at 984×1092, compared with "
        "`4edcae36`. Its maximum delta was 35/255 and the matching quarry 2× view was identical. "
        "The hosted QA result compared `8ebf8c75` with `faa727d4` at 960×540. It measured 12 pixels "
        "at 37/255 in the opening, five at 28/255 in the revealed camp and zero in the revealed-camp pinch. "
        "The quarry and world-scale numbers refer to different views, resolutions and base revisions.", "",
    ])
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--scale-input", required=True, type=Path)
    parser.add_argument("--quarry-input", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--base-revision", required=True)
    parser.add_argument("--head-revision", required=True)
    args = parser.parse_args()
    quarry, quarry_receipts = compare_quarry(args.quarry_input, args.output, args.head_revision)
    scale, scale_receipt = compare_scale(args.scale_input, args.output, args.base_revision, args.head_revision)
    report = {"captures": {**quarry, **scale}, "quarry": quarry_receipts, "world_scale": scale_receipt}
    (args.output / "comparison.json").write_text(json.dumps(report, indent=2) + "\n")
    (args.output / "README.md").write_text(markdown(report))
    print(markdown(report))


if __name__ == "__main__":
    main()

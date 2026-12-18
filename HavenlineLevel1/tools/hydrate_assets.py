"""Restore versioned Level 1 assets before importing the Godot project."""
import argparse
import hashlib
import json
import struct
from concurrent.futures import ThreadPoolExecutor
import os
import re
from pathlib import Path
import tempfile
from urllib.request import urlopen

PROJECT = Path(__file__).resolve().parents[1]
STUDIO = PROJECT / "assets" / "studio"
FURNACE = "hearth_trial_02.glb"
PARTS = (
    ("hearth_trial_02.part00", "3d3a9855b1be7cbf8a31912f3da8b6f2a0c26ac5dfe2f206e1a5d577c4031a94"),
    ("hearth_trial_02.part01", "9a5f638862150a88caea1f5b9ca0b53d98e88e9e773209828a5fc7e37fb307da"),
    ("hearth_trial_02.part02", "852b0f438a598ce48c52ee23963bebbeb9eca20c8ac722f128460258eefeca95"),
)
EXPECTED = {
    FURNACE: "35d5529066168834ed87c09e0db6f98bf058f5a75b0175c57e0e78bbc2a70f5a",
    "purchase_pad_v5.glb": "d938ed53778f135359d4a345603a84353a7d02daddc0ff6e389453101119b7cb",
    "starter_ground_wood_lod.glb": "31378ac3c6b21fbc0fdcfe597333794a7fe8b36c628a53956ad6bc0956fd1554",
    "wood_bundle_v3.glb": "1004ea2f41751bf79ad10ab0165c60a05e5ee581d35095913a0794f16931abd9",
}

# The W1 portrait and launch icons are LFS objects in #170. CI checks out
# the studio assets directly and fetches this small, pinned set separately.
STORE_RENDER_REF = "2f13cbfcc5579ad78a3b869ec1b92806fdd81efc"
W1_ART_REF = "b8970f04c88af6adef57d2c40470cf0135d4b857"
W1_ART = (
    "assets/field_ui/c1_coatA190_portrait.png",
    "assets/app_icon/adaptive_background_432x432.png",
    "assets/app_icon/adaptive_foreground_432x432.png",
    "assets/app_icon/icon.png",
    "assets/app_icon/main_192x192.png",
    "assets/app_icon/monochrome_432x432_alt_firebox_cutout.png",
)
W1_MODELS_REF = "3aa8918327ba8937173018691a57061415bd4759"
# Software-GL profiles hydrate the PR base and pre-scale checkouts with THIS
# script (--w1-art-only). Those checkouts still carry the pre-v8 forester
# pointer, so fall back to the older pinned revision when the pointer's digest
# does not match the primary revision. The digest/size check itself is unchanged.
W1_MODELS_FALLBACK_REFS = ("d4cc9546a6b3d71e6e5fbf81117e8e2c3466bfcf",)
W1_MODELS = (
    "assets/settlement_people/crew_forester_m.glb",
    "assets/settlement_people/crew_hauler_f.glb",
    "assets/settlement_people/crew_ballista_m.glb",
    "assets/settlement_people/cust_bald_m.glb",
    "assets/settlement_people/cust_brown_f.glb",
    "assets/settlement_people/cust_bun_f.glb",
    "assets/field/raider.glb",
    "assets/field/pilferer.glb",
    "assets/field/pilferer_sacks.glb",
    "assets/field/alpha_wolf.glb",
    "assets/field/polar_bear.glb",
)
LFS_POINTER = re.compile(
    rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n"
)


def hydrate_w1_art(project=None):
    project = PROJECT if project is None else project
    _hydrate_lfs(project, W1_ART_REF, W1_ART)
    _hydrate_lfs(project, W1_MODELS_REF, W1_MODELS)
    hydrate_store_renders(project)
    # The square and paired historical revisions carry different mesh pointers.
    panel = "assets/field_camp/snowbound_palisade.obj"
    source = project / panel
    if source.is_file() and source.stat().st_size <= 256:
        pointer = LFS_POINTER.fullmatch(source.read_bytes())
        if pointer and pointer[1] == b"d3a32e2a487becd91b33755e8e5b065bc83b840c1282b01d3eaab16de9588f8a":
            _hydrate_lfs(project, "b8a690cf8ba0a4bec8b8fd62646313e07b607d96", (panel,))


def hydrate_store_renders(project):
    directory = project / "store" / "renders"
    manifest = directory / "manifest.json"
    if not manifest.is_file():  # Historical comparison checkouts predate the store.
        return
    slots = json.loads(manifest.read_text(encoding="utf-8"))["slots"]

    def fetch(slot):
        entry = slots[slot]
        if not re.fullmatch(r"[a-z0-9_-]+", slot) or entry["file"] != slot + ".png":
            raise SystemExit(f"Invalid store render path for {slot}")
        path = directory / entry["file"]
        _hydrate_lfs(project, STORE_RENDER_REF, [path.relative_to(project).as_posix()])
        verify(path, entry["sha256"])

    with ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(fetch, [slot for slot in slots if slots[slot]["file"]]))


def _hydrate_lfs(project, revision, assets):
    for relative in assets:
        target = project / relative
        # Skip assets absent from historical checkouts.
        if not target.is_file() or target.stat().st_size > 256:
            continue
        pointer = LFS_POINTER.fullmatch(target.read_bytes())
        if not pointer:
            continue
        digest, size_bytes = pointer.groups()
        size = int(size_bytes)
        if not 0 < size <= 16 * 1024 * 1024:
            raise SystemExit(f"Invalid LFS byte count: {relative}")
        candidates = [revision]
        if revision == W1_MODELS_REF:
            candidates += [r for r in W1_MODELS_FALLBACK_REFS if r != revision]
        payload = None
        for candidate in candidates:
            url = f"https://media.githubusercontent.com/media/ksolo21-web/HAVENLINE/{candidate}/HavenlineLevel1/{relative}"
            with urlopen(url, timeout=30) as response:
                fetched = response.read(size + 1)
            if len(fetched) == size and hashlib.sha256(fetched).hexdigest().encode("ascii") == digest:
                payload = fetched
                break
        if payload is None:
            raise SystemExit(f"LFS object does not match its pointer: {relative}")
        fd, tmp_name = tempfile.mkstemp(prefix=".w1-art-", dir=target.parent)
        temporary = Path(tmp_name)
        try:
            with os.fdopen(fd, "wb") as output:
                output.write(payload)
            temporary.replace(target)
        finally:
            temporary.unlink(missing_ok=True)


def verify(path, expected):
    with path.open("rb") as handle:
        actual = hashlib.file_digest(handle, "sha256").hexdigest()
    if actual != expected:
        raise SystemExit(f"Checksum mismatch: {path.name}")

def stage_embedded_images():
    # A fresh import may resolve extracted textures before the editor has
    # written them. Seed only the embedded, named images from this mesh.
    path = PROJECT / "assets/tools/axe-meshy.glb"
    if not path.exists():
        return
    raw = path.read_bytes()
    size, kind = struct.unpack_from("<I4s", raw, 12)
    if raw[:4] != b"glTF" or kind != b"JSON":
        raise ValueError("Expected the hydrated axe mesh")
    doc = json.loads(raw[20:20+size])
    for image in doc["images"]:
        name = image["name"]
        if name not in {"normal", "Image_0", "Image_1"}:
            raise ValueError("Unrecognized embedded image")
        ext = {"image/png": "png", "image/jpeg": "jpg"}[image["mimeType"]]
        target = path.with_name(f"{path.stem}_{name}.{ext}")
        if not target.exists():
            view = doc["bufferViews"][image["bufferView"]]
            start = 28 + size + view.get("byteOffset", 0)
            target.write_bytes(raw[start:start + view["byteLength"]])


def main():
    hydrate_w1_art()
    stage_embedded_images()
    for name, digest in EXPECTED.items():
        if name != FURNACE:
            verify(STUDIO / name, digest)
    sources = [(STUDIO / "parts" / name, digest) for name, digest in PARTS]
    for source, digest in sources:
        verify(source, digest)
    target = STUDIO / FURNACE
    if target.exists():
        verify(target, EXPECTED[FURNACE])
    else:
        fd, tmp_name = tempfile.mkstemp(prefix=".hearth-", dir=STUDIO)
        tmp = Path(tmp_name)
        try:
            with os.fdopen(fd, "wb") as output:
                assembled = hashlib.sha256()
                for source, expected in sources:
                    part = hashlib.sha256()
                    with source.open("rb") as handle:
                        while data := handle.read(1024 * 1024):
                            part.update(data)
                            assembled.update(data)
                            output.write(data)
                    if part.hexdigest() != expected:
                        raise SystemExit(f"Checksum changed while reading: {source.name}")
            if assembled.hexdigest() != EXPECTED[FURNACE]:
                raise SystemExit("Assembled furnace checksum mismatch")
            os.link(tmp, target)
        finally:
            tmp.unlink(missing_ok=True)
    print("Verified all four Level 1 studio assets.")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--w1-art-only", type=Path, metavar="PROJECT")
    arguments = parser.parse_args()
    if arguments.w1_art_only is None:
        main()
    else:
        hydrate_w1_art(arguments.w1_art_only)

#!/usr/bin/env python3
"""Measure comparative shelter GLB ingestion in fresh Godot processes, not gameplay FPS."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import resource
import statistics
import subprocess
import tempfile

ASSETS = {
    "detail": "78e8483453aabff0a2321a85bf27c00106268133cbc82642f993fb0259c17151",
    "master": "fe5986cc8434dc0888e51a05c468ea10906212ef602a4ac0610766647f4b3ca9",
}
PROBE = """extends SceneTree
func _initialize() -> void:
 call_deferred("_measure")
func _measure() -> void:
 var asset: String = OS.get_cmdline_user_args()[0]
 var start: int = Time.get_ticks_usec()
 var document := GLTFDocument.new()
 var state := GLTFState.new()
 if document.append_from_file(asset,state)!=OK:
  quit(2)
  return
 var node := document.generate_scene(state)
 if not node:
  quit(3)
  return
 var us: int = Time.get_ticks_usec()-start
 var meshes: int = node.find_children("*","MeshInstance3D",true,false).size()
 print("SHELTER_IMPORT ",JSON.stringify({"load_us":us,"mesh_nodes":meshes,"engine":Engine.get_version_info().get("string"),"display":DisplayServer.get_name()}))
 node.free()
 quit(0 if meshes==1 else 4)
"""


def probe(args, project, asset):
    # A new child process and project are used per sample. The OS file cache
    # is intentionally left alone. No imported scene or game save is touched.
    env = dict(os.environ, XDG_CONFIG_HOME=str(project / "config"),
               XDG_DATA_HOME=str(project / "data"), XDG_CACHE_HOME=str(project / "cache"))
    with tempfile.TemporaryFile(mode="w+") as log:
        proc = subprocess.Popen([args.godot, "--headless", "--path", str(project),
                                 "--script", "res://benchmark.gd", "--", str(asset)],
                                env=env, stdout=log, stderr=subprocess.STDOUT)
        _, status, usage = os.wait4(proc.pid, 0)
        proc.returncode = os.waitstatus_to_exitcode(status)
        log.seek(0)
        output = log.read()
        rows = [line.removeprefix("SHELTER_IMPORT ") for line in output.splitlines()
                if line.startswith("SHELTER_IMPORT ")]
        if proc.returncode != 0 or len(rows) != 1:
            raise RuntimeError(output)
    # Linux ru_maxrss is KiB and belongs to the timed child, not the parent.
    return {**json.loads(rows[0]), "peak_process_rss_kib": usage.ru_maxrss}


def run(args):
    available = {"master": args.master.resolve(), "detail": args.detail.resolve()}
    report = {
        "scope": "Linux/Godot headless GLTFDocument ingestion; not export, Android, GPU, RSS delta or frame performance",
        "repetitions_per_asset": args.samples,
        "data": {},
    }
    for key, path in available.items():
        with path.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        if digest != ASSETS[key]:
            raise ValueError(f"{key} GLB does not match the registered SHA-256")
        report["data"][key] = {"asset_sha256": digest, "asset_bytes": path.stat().st_size, "samples": []}
    with tempfile.TemporaryDirectory(prefix="t11-shelter-bench-") as tmp:
        for repeat in range(args.samples):
            for key in (("detail", "master") if repeat % 2 == 0 else ("master", "detail")):
                project = Path(tmp) / f"{repeat}-{key}"
                project.mkdir()
                (project / "project.godot").write_text('config_version=5\n[application]\nconfig/name="T11 import probe"\n')
                (project / "benchmark.gd").write_text(PROBE)
                samples = report["data"][key]["samples"]
                samples.append(probe(args, project, available[key]))
    for row in report["data"].values():
        for name in ("load_us", "peak_process_rss_kib"):
            row[f"median_{name}"] = statistics.median(sample[name] for sample in row["samples"])
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot4")
    parser.add_argument("--master", required=True, type=Path)
    parser.add_argument("--detail", required=True, type=Path)
    parser.add_argument("--samples", type=int, default=6, choices=range(1, 25), metavar="1..24")
    cli = parser.parse_args()
    print(json.dumps(run(cli), indent=2))

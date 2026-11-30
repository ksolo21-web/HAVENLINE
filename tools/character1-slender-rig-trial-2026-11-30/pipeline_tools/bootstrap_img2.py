#!/usr/bin/env python3
"""Recreate the pinned, project-local img2 source runtime; no global skill install."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SOURCES = (
    ("img2threejs-plugin-character", "https://github.com/img2threejs/plugin-character.git", "796dd9caf3f299958cf75b2294f54b37dc23ada9"),
    ("img2threejs-harness", "https://github.com/img2threejs/img2.git", "76c6fd99912e4964c6df55dcfa25305eeb3db020"),
)


def main():
    for name, url, revision in SOURCES:
        path = ROOT / name
        if not path.exists():
            subprocess.run(["git", "clone", "--filter=blob:none", url, str(path)], check=True)
        if not (path / ".git").exists():
            raise RuntimeError(f"{path} exists but is not the expected source checkout")
        origin = subprocess.check_output(["git", "remote", "get-url", "origin"], cwd=path, text=True).strip()
        if origin != url:
            raise RuntimeError(f"Unexpected origin for {path}; left untouched")
        dirty = subprocess.check_output(["git", "status", "--porcelain"], cwd=path, text=True).strip()
        if dirty:
            raise RuntimeError(f"{path} has local changes; left untouched")
        subprocess.run(["git", "fetch", "--depth", "1", "origin", revision], cwd=path, check=True)
        subprocess.run(["git", "checkout", "--detach", revision], cwd=path, check=True)
        observed = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=path, text=True).strip()
        if observed != revision:
            raise RuntimeError(f"Revision verification failed for {path}")
    runtime = ROOT / "img2-runtime"
    runtime.mkdir(exist_ok=True)
    link = runtime / "harness"
    target = ROOT / "img2threejs-harness"
    if link.exists() or link.is_symlink():
        if link.resolve() != target.resolve():
            raise RuntimeError("Existing runtime link points elsewhere; left untouched")
    else:
        link.symlink_to(target, target_is_directory=True)
    print(f"Pinned source runtime ready. IMG2_HOME={runtime}")


if __name__ == "__main__":
    main()

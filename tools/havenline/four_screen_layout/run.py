"""Run one native cell with a private HOME and a disposable field save."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from time import monotonic

here = Path(__file__).resolve().parent
project, cell = Path(sys.argv[1]).resolve(), sys.argv[2]
screens = json.loads((here / "screens.json").read_text())
if cell == "--panel":
    panel = sys.argv[3]
    cells = [name for name, spec in screens.items() if spec["panel"] == panel]
    if not cells:
        sys.exit(f"No cells configured for {panel}")
    results = [subprocess.run([sys.executable, __file__, str(project), name]).returncode for name in cells]
    sys.exit(int(any(results)))
spec = screens[cell]
w, h = spec["size"]
dpi = spec["density"]
out = here / "output" / cell
out.mkdir(parents=True, exist_ok=True)
with TemporaryDirectory(prefix="havenline-l1-v3-four-screen-") as private:
    profile = Path(private)
    (profile / "L1-DISPOSABLE").write_text("HAVENLINE-ALFRED-V3-DISPOSABLE\n")
    env = {"PATH":os.environ["PATH"], "HOME":private, "LIBGL_ALWAYS_SOFTWARE":"1",
           "GALLIUM_DRIVER":"llvmpipe", "LP_NUM_THREADS":"4", "LANG":"C.UTF-8"}
    for key in ("DATA", "CONFIG", "CACHE"):
        env[f"XDG_{key}_HOME"] = str(profile / key.lower())
    args = ["xvfb-run", "-a", "--server-args", f"-screen 0 {max(2200,w)}x{max(2600,h)}x24 -dpi {dpi}",
            shutil.which("godot"), "--rendering-method", "gl_compatibility", "--windowed",
            "--resolution", f"{w}x{h}", "--fixed-fps", "60", "--audio-driver", "Dummy",
            "--path", str(project), "--script", "res://four_screen_probe/probe.gd", "--",
            "--l1-disposable-profile="+private, "--screen="+cell, "--output="+str(out)]
    with (out / "engine.log").open("w") as log:
        started = monotonic()
        code = subprocess.run(args,cwd=profile,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=480).returncode
    seconds = round(monotonic() - started, 2)
    errors = any(line.startswith(("ERROR:", "SCRIPT ERROR:")) for line in (out/"engine.log").read_text().splitlines())
    if not (out/"layout.json").exists():
        sys.exit(f"{cell} produced no layout.json (engine exit {code}). See engine.log.")
    report = json.loads((out/"layout.json").read_text())
    print(cell, report["checks"], "assertion failures", len(report["failures"]), "seconds", seconds)
    sys.exit(int(bool(code or errors or not all(report["checks"].values()))))

"""Run one native cell with a private HOME and a disposable field save."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

here = Path(__file__).resolve().parent
project, cell = Path(sys.argv[1]).resolve(), sys.argv[2]
w, h, dpi, _ = json.loads((here / "screens.json").read_text())[cell]
out = here / "output" / cell
out.mkdir(parents=True, exist_ok=True)
with TemporaryDirectory(prefix="havenline-l1-v3-four-screen-") as private:
    profile = Path(private)
    (profile / "L1-DISPOSABLE").write_text("HAVENLINE-ALFRED-V3-DISPOSABLE\n")
    env = {"PATH":os.environ["PATH"], "HOME":private, "LIBGL_ALWAYS_SOFTWARE":"1",
           "GALLIUM_DRIVER":"llvmpipe", "LP_NUM_THREADS":"4", "LANG":"C.UTF-8"}
    for key in ("DATA", "CONFIG", "CACHE"):
        env[f"XDG_{key}_HOME"] = str(profile / key.lower())
    args = ["xvfb-run", "-a", "--server-args", f"-screen 0 2200x2600x24 -dpi {dpi}",
            shutil.which("godot"), "--rendering-method", "gl_compatibility", "--windowed",
            "--resolution", f"{w}x{h}", "--fixed-fps", "60", "--audio-driver", "Dummy",
            "--path", str(project), "--script", "res://four_screen_probe/probe.gd", "--",
            "--l1-disposable-profile="+private, "--screen="+cell, "--output="+str(out)]
    with (out / "engine.log").open("w") as log:
        code = subprocess.run(args,cwd=profile,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=480).returncode
    errors = any(line.startswith(("ERROR:", "SCRIPT ERROR:")) for line in (out/"engine.log").read_text().splitlines())
    report = json.loads((out/"layout.json").read_text())
    print(cell, report["checks"], "assertion failures", len(report["failures"]))
    sys.exit(int(bool(code or errors or not all(report["checks"].values()))))

from pathlib import Path
import json, tempfile, shutil, subprocess, sys
source, candidate = map(Path, sys.argv[1:3])
variants = [
    ("repeat_milestone", lambda x: x["levels"][-1].__setitem__("exit", "Reset the camp and grant the milestone on every resume.")),
    ("unreleased_world", lambda x: x["rules"].__setitem__("world_exit", "Immediately and automatically load unreleased World 2.")),
    ("truthy_nonstring", lambda x: x["levels"][-1].__setitem__("exit", {"placeholder": True})),
]
late = Path("Data/levels/world1_l11_l50.json")
def run(verifier, directory):
    p = subprocess.run([sys.executable, str(verifier), "--data-dir", str(directory)], capture_output=True, text=True, timeout=30)
    assert "Traceback" not in p.stdout + p.stderr
    return p.returncode, [s for s in p.stdout.splitlines() if s.startswith(("FAIL", "RESULT:"))]
rows = []
with tempfile.TemporaryDirectory() as folder:
    fixture = Path(folder)
    shutil.copytree(source / "Data", fixture / "Data")
    shutil.copytree(source / "Docs", fixture / "Docs")
    data = fixture / late
    good = data.read_bytes()
    b = source / late.parent / "verify_world1_l11_l50.py"
    c = candidate / late.parent / "verify_world1_l11_l50.py"
    assert run(b, data.parent)[0] == run(c, data.parent)[0] == 0
    for label, mutate in variants:
        obj = json.loads(good)
        mutate(obj)
        data.write_text(json.dumps(obj, indent=2) + "\n")
        before, after = run(b, data.parent), run(c, data.parent)
        assert before[0] == 0 and after[0] != 0 and any(s.startswith("FAIL  EXIT") or s.startswith("FAIL EXIT") for s in after[1]), (label, before, after)
        rows.append({"case":label,"published_verifier":before,"candidate_verifier":after})
print(json.dumps(rows, indent=2))

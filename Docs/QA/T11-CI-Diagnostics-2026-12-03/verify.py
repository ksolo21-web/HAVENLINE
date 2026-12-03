import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import textwrap

workflow = Path(sys.argv[1]).read_text()
loop = textwrap.dedent(workflow.split("- name: Run placement and native regressions", 1)[1].split("run: |\n", 1)[1].split("      - name:", 1)[0])
assert "exit \"$failed\"" in loop
suites = "qa_t11_basic_placement qa_camp_raid qa_field_camp_controls qa_field_run_input qa_camp_gate_routes".split()
candidate = loop.replace('2>&1; then', '2>&1 && ! grep -Eq "^(SCRIPT ERROR:|Parse Error:)" "t11-ci/$check.log"; then')
assert candidate != loop

def evaluate(kind, shell):
    with tempfile.TemporaryDirectory(prefix="havenline-t11-ci-probe-") as d:
        root = Path(d)
        suites_dir = root / "HavenlineLevel1/tests"
        suites_dir.mkdir(parents=True)
        (root / "t11-ci").mkdir()
        (root / "HavenlineLevel1/project.godot").write_text('config_version=5\n[application]\nconfig/name="Disposable CI test"\n')
        for suite in suites:
            code = 'extends SceneTree\nfunc _initialize():\n\tquit(0)\n'
            if suite == suites[0]:
                if kind == "hard":
                    code = code.replace("quit(0)", "quit(1)")
                elif kind == "diagnostic":
                    code = 'extends SceneTree\nfunc _initialize():\n\tcall_deferred("invalid_runtime_operation")\n\tcall_deferred("quit",0)\nfunc invalid_runtime_operation():\n\tvar unset: Variant = null\n\tunset.missing()\n'
            (suites_dir / (suite+".gd")).write_text(code)
        engine = shutil.which("godot")
        assert engine
        # Both workflows keep their exact invocation but allocate synthetic
        # XDG paths beneath this disposable tree for automatic cleanup.
        loop_scoped = shell.replace("/tmp/havenline-t11-ci.XXXXXX",str(root/"profile.XXXXXX"))
        run = subprocess.run(["bash","-c",loop_scoped],cwd=root,env={**os.environ,"PATH":str(Path(engine).parent)+os.pathsep+os.environ["PATH"]},capture_output=True,text=True,timeout=30)
        log = (root / "t11-ci" / (suites[0]+".log")).read_text()
        if kind=="diagnostic":
            assert "SCRIPT ERROR:" in log, log
        return run

for kind, want_base, want_fix in [("clean",0,0),("hard",1,1),("diagnostic",0,1)]:
    for variant, shell, wanted in [("baseline",loop,want_base),("candidate",candidate,want_fix)]:
        run=evaluate(kind,shell)
        assert run.returncode==wanted, (kind,variant,run.returncode,run.stdout,run.stderr)
        print(f"PASS {kind} {variant}: exit {run.returncode}")
print("RESULT 6/6 (30 disposable Godot launches)")

import ast
import json
import tempfile
from pathlib import Path
import runner as r

PARSER = "tests/test_integrated_tree_regrowth.gd"
ORDINARY = "tests/qa_level1_completion.gd"
entries = json.loads(Path("manifest.json").read_text())["entries"]
known = entries[PARSER]["diagnostic"]
assertion = entries[ORDINARY]["diagnostic"]

def witness(path, known_mode, code, lines):
    original = r.run_phase
    def fake(command, project, env, contents, timeout, watch_parser=False):
        if known_mode is not None and command[-1] != known_mode:
            return 0
        contents.write(("Godot Engine 4.7.2\n" + "\n".join(lines) + "\n").encode())
        return code
    r.run_phase = fake
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp)
        try:
            row = r.run_suite(out, path, "unused-godot", out, entries[path])
            r.write_junit(out / "result.xml", [row])
            xml = (out / "result.xml").read_text()
            return {"status": row.status, "unexpected": row.unexpected, "junit_skipped": "<skipped " in xml}
        finally:
            r.run_phase = original

mode=entries[ORDINARY]["phase"]
results={
  "ordinary_known":witness(ORDINARY,mode,1,[assertion]),
  "ordinary_companion_error":witness(ORDINARY,mode,1,[assertion,"ERROR: independent failure"]),
  "ordinary_timeout":witness(ORDINARY,mode,None,[assertion]),
  "ordinary_crash":witness(ORDINARY,mode,-11,[assertion]),
  "parser_known":witness(PARSER,None,-9,[known]),
  "parser_wrong_first":witness(PARSER,None,-9,["SCRIPT ERROR: Parse Error: different missing resource",known]),
  "parser_known_then_new_error":witness(PARSER,None,-9,[known,"SCRIPT ERROR: Parse Error: different missing resource"]),
  "parser_known_then_abnormal_exit":witness(PARSER,None,-11,[known]),
  "parser_without_observed_kill_zero":witness(PARSER,None,0,[known]),
}
expect_skip={"ordinary_known","parser_known","parser_known_then_new_error","parser_known_then_abnormal_exit","parser_without_observed_kill_zero"}
assert {k for k,v in results.items() if v["junit_skipped"] and not v["unexpected"]}==expect_skip
assert len(entries)==12
phases=r.SCENARIOS[ORDINARY]
full_tree=ast.parse(Path("campaign_driver.py").read_text())
def names(key):
    return next(ast.literal_eval(node.value) for node in ast.walk(full_tree) if isinstance(node,ast.Assign) and any(isinstance(t,ast.Name) and t.id==key for t in node.targets))
campaign=names("campaign_phases")
historical=names("original_phases")
assert len(phases[0].modes)==len(historical)==16 and len(campaign)==10
assert phases[0].modes == tuple("--settlement-qa="+m for m in historical)
assert phases[1].modes == (mode,) and mode.removeprefix("--settlement-qa=") not in campaign
print(json.dumps({"cases":results,"manifest_entries":len(entries),"historical":historical,"campaign":campaign,"triage_probe":mode},indent=2))

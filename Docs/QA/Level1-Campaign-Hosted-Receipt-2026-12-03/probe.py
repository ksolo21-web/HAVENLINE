import tempfile
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
import runner, completion

checks = 0
def check(label, condition):
    global checks
    assert condition, label
    checks += 1
    print("PASS", label)

def fake_exit(_command, _project, _env, contents, _timeout, _watch_parser):
    contents.write(b"Godot Engine v4.7.2\n")
    return 0

def scenario(log, expected):
    with tempfile.TemporaryDirectory() as tmp:
        p = Path(tmp)
        with patch.object(completion.subprocess, "run", return_value=SimpleNamespace(stdout=log, stderr="", returncode=0)):
            try:
                r = completion.run_phase(p, p/"fixture.gd", p, p/"xdg", "campaign-reopen", p)
                found = r["exit_code"] == 0
            except (RuntimeError, ValueError):
                found = False
    check("completion receipt accepted=" + str(expected) + " " + repr(log[:60]), found is expected)

with tempfile.TemporaryDirectory() as tmp:
    p = Path(tmp)
    with patch.object(runner, "run_phase", side_effect=fake_exit) as mocked:
        result = runner.run_suite(p, "tests/qa_level1_completion.gd", "godot", p/"out", {})
    check("exact shard recognizes bare zero-exit phases as PASS", result.status == "PASS")
    check("exact shard made 17 launches but ran no 10-phase campaign sequence", mocked.call_count == 17)

good = 'SETTLEMENT_QA {"failures":[],"checks":{"reopened":true}}\n'
scenario("", False)
scenario("Godot Engine v4.7.2\n", False)
scenario(good, True)
scenario(good+good, False)
scenario(good+'WARNING: evidence missing\n', False)
scenario('SETTLEMENT_QA {"failures":["wrong level"],"checks":{}}\n', False)
print(f"{checks}/{checks}")

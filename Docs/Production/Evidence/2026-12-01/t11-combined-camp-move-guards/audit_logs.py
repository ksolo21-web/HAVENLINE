import json
from pathlib import Path

expected = {
    "alpha-retry.log": (2,13), "caption-off.log": (2,9),
    "caption-on.log": (2,9), "paid.log": (2,7),
    "dock.log": (1,22), "pause.log": (2,17), "pause-fault.log": (2,18)
}
prefix = "T11_BASIC_PLACEMENT "
results = {}
for name, (processes, assertions) in expected.items():
    log = Path(__file__).with_name(name).read_text()
    rows = [json.loads(line[len(prefix):]) for line in log.splitlines() if line.startswith(prefix)]
    assert len(rows) == len({row["pid"] for row in rows}) == processes, name
    assert sum(len(row["checks"]) for row in rows) == assertions, name
    assert all(value is True for row in rows for value in row["checks"].values()), name
    assert not any(line.startswith(("ERROR:", "SCRIPT ERROR:")) for line in log.splitlines()), name
    results[name] = assertions
print(json.dumps({"assertions": sum(results.values()), "runs": results}, indent=2))

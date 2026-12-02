# Level 1 headless suites

Use Godot 4.7.2 stable. From the repository root:

```sh
python3 HavenlineLevel1/tools/hydrate_assets.py
godot --headless --audio-driver Dummy --path HavenlineLevel1 --editor --import --quit
python3 -m unittest discover -s tools/havenline/level1
python3 tools/havenline/level1/run_level1_suites.py --list
python3 tools/havenline/level1/run_level1_suites.py --out level1-results \
  --json level1-results/results.json --junit level1-results/junit.xml
```

Use `--only 'tests/qa_field_*.gd'` to select suites, `--shard 2/4` to run one stable partition, and `--godot /path/to/godot` to select an executable. The runner follows inherited scripts to `SceneTree`. Route and fixture helpers are listed with their exclusion reasons. Each script is launched once with its default arguments and a private home, temporary directory, and XDG paths. Archived scenarios that require additional modes or fixture files still use their own launchers.

The baseline manifest records the first diagnostic for each failing default launch on `dd4b1a17`. Some of those launches fail because the suite needs its archived scenario. `expected_fail` keeps a failing launch visible as `QUARANTINED` and an unexpected pass fails the gate so the entry can be deleted. `timeout_override` sets a suite-specific `timeout_seconds` in place of the 240-second default. A failure, a stale quarantine, or an engine error outside a quarantine makes the process exit nonzero.

Review the manifest as #124, #125 and #126 merge. Delete each entry once its repaired default launch passes. The `owner_pr` routes each item for review. The JSON report preserves raw outcomes as well as quarantine status.

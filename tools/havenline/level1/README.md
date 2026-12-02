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

Use `--only 'tests/qa_field_*.gd'` to select suites, `--shard 2/4` to run one partition, and `--godot /path/to/godot` to select an executable. The runner follows inherited scripts to `SceneTree` and lists excluded helpers.

Each scenario gets private HOME, XDG and temporary directories. Suites that require guarded saves also receive the disposable marker, CLI flag and specified earned fixture. Cold-restart phases reuse that scenario’s private save across separate Godot processes. Logs record the fixture, mode, exit code and outcome of each launch. The 2,500-bundle carry test has a 1,800-second per-launch budget for its real disk commits. Other launch budgets default to 240 seconds.

Each expected failure has a triage category, a reason, an owner PR, and the exact phase and diagnostic. An unexpected pass requires removing its entry. A new diagnostic in a running campaign phase, a failure in a different phase, or a timeout fails CI. For quarantined previews that cannot compile, the runner records the first parser error and stops that launch. Those results provide no evidence about runtime checks beyond the missing dependency. The JSON report retains the raw result alongside the quarantine status.

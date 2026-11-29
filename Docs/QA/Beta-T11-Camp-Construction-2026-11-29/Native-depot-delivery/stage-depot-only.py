from pathlib import Path
import sys,difflib,hashlib
proj=Path(sys.argv[1]).resolve()
m=proj/'QA_T11_DELIVERY_MARK'
assert m.is_file() and not m.is_symlink() and m.read_text()=='T11-REAL-DEPOT-TOUCH-DISPOSABLE\n'
p=proj/'field_settlement_loop.gd'
assert not p.is_symlink() and p.stat().st_nlink==1
assert hashlib.sha256(p.read_bytes()).hexdigest()==sys.argv[2]
orig=p.read_text()
needle='func advance(dt: float) -> void:\n'
assert orig.count(needle)==1
new=orig.replace(needle,needle+'''	# QA only: retain actual native context/depot selection and handoff,
	# while isolating autonomous work demand and unrelated custody changes.
	if OS.get_cmdline_user_args().has("--t11-depot-only-step") and FileAccess.get_file_as_string("res://QA_T11_DELIVERY_MARK")=="T11-REAL-DEPOT-TOUCH-DISPOSABLE\\n":
		world.context.tick(world,dt)
		world._step_receivers(world.context.selected())
		return
''',1)
p.write_text(new)
Path(__file__).with_name('private-depot-step-review.patch').write_text(''.join(difflib.unified_diff(orig.splitlines(keepends=True),new.splitlines(keepends=True),fromfile='prior-qa/field_settlement_loop.gd',tofile='disposable-qa/field_settlement_loop.gd')))

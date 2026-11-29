import pathlib,hashlib,sys,difflib
project=pathlib.Path(sys.argv[1]).resolve()
marker=project/'QA_SINGLE_LEDGER_TOUCH_MARK'
assert marker.is_file() and not marker.is_symlink() and marker.read_text()=='T11-SINGLE-LEDGER-TOUCH-DISPOSABLE\n'
path=project/'field_settlement_loop.gd'
assert not path.is_symlink() and path.stat().st_nlink==1
assert hashlib.sha256(path.read_bytes()).hexdigest()=='a3f137d894c91a70d483af1bda476b2cdcec00ef76a95a50167aaba2647f4d6d'
before=path.read_text()
needle='func advance(dt: float) -> void:\n\texchange.advance(dt)'
assert before.count(needle)==1
after=before.replace(needle,'''func advance(dt: float) -> void:
	# QA stage only: stop autonomous consumption without removing actual rails,
	# collision, native touch handlers, motion, gate or HUD controls.
	if OS.get_cmdline_user_args().has("--t11-freeze-fixture-work") and FileAccess.get_file_as_string("res://QA_SINGLE_LEDGER_TOUCH_MARK")=="T11-SINGLE-LEDGER-TOUCH-DISPOSABLE\\n":
		return
	exchange.advance(dt)''')
path.write_text(after)
pathlib.Path(__file__).with_name('private-ambient-work-pause.patch').write_text(''.join(difflib.unified_diff(before.splitlines(keepends=True),after.splitlines(keepends=True),fromfile='reference/field_settlement_loop.gd',tofile='disposable-qa/field_settlement_loop.gd')))

import hashlib, pathlib, sys, difflib
project=pathlib.Path(sys.argv[1]).resolve()
mark=project/'QA_SINGLE_LEDGER_MARK'
assert mark.is_file() and not mark.is_symlink() and mark.read_text()=='T11-SINGLE-LEDGER-DISPOSABLE\n'
p=project/'field_inventory.gd'
assert not p.is_symlink() and p.stat().st_nlink==1
assert hashlib.sha256(p.read_bytes()).hexdigest()=='55e410fdc8c927986c7cb7012e5c553ded7cac1becac3d551b1b776c4840e49f'
orig=p.read_text(); s=orig
def once(a,b):
 global s
 assert s.count(a)==1,a
 s=s.replace(a,b,1)
once('extends RefCounted\n','''extends RefCounted
# Experimental recipe receipt, QA-only patch in a disposable copy.
const QA_SINGLE = preload("res://qa_t11_single/synthetic_contract.gd")
var qa_single_completed: Dictionary = {}
''')
once('\t\tstate.settlement = settlement.duplicate(true)\n\treturn state','\t\tstate.settlement = settlement.duplicate(true)\n\tif not qa_single_completed.is_empty():\n\t\tstate[QA_SINGLE.FIELD] = qa_single_completed.duplicate(true)\n\treturn state')
once('func restore(data: Variant) -> bool:\n\tif not data is Dictionary: return false','''func restore(data: Variant) -> bool:
	if not data is Dictionary: return false
	var qa_receipt := {}
	if data.has(QA_SINGLE.FIELD):
		if data.get("version") != SAVE_VERSION or not QA_SINGLE.valid_receipt(data[QA_SINGLE.FIELD]):
			return false
		qa_receipt = QA_SINGLE.expected_receipt()
		data = data.duplicate()
		data.erase(QA_SINGLE.FIELD)''')
once('\tif balances.values().any(func(n): return n != 0):','''	# Explicit new raw resource sink; never touch existing sinks or prices.
	if not qa_receipt.is_empty():
		for kind: String in qa_receipt.debits:
			balances[kind] -= int(qa_receipt.debits[kind])
	if balances.values().any(func(n): return n != 0):''')
assert s.endswith('\treturn true\n')
s=s[:-len('\treturn true\n')]+'\tqa_single_completed = qa_receipt\n\treturn true\n'
p.write_text(s)
pathlib.Path(__file__).with_name('private-field-inventory-review.patch').write_text(''.join(difflib.unified_diff(orig.splitlines(keepends=True),s.splitlines(keepends=True), fromfile='reference/field_inventory.gd',tofile='disposable-qa/field_inventory.gd')))

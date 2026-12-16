extends "res://tests/qa_account_cloud_restore.gd"
const Book = preload("res://mission_book.gd")

func run() -> void:
	var cloud := Cloud.new()
	cloud.remote.owner = OWNER
	var a := device(cloud,"a")
	var ledger: Book = a.book.mission_book()
	ledger.record("craft",1)
	for id in ["3","5","7","10"]:
		ledger.confirm(int(id),Book.catalog.levels[id].grants)
	check(ledger.reserve("5",1,"reserved"),"store reservation")
	var expected: Dictionary = ledger.state.duplicate(true)
	check(sync_of(a)=="synced","sync mission state")
	var b := device(cloud,"b")
	check(b.save.commit(b.book)==OK,"initial device save")
	check(sync_of(b)=="conflict","staged cloud revision")
	check(resolve_of(b,Replica.CLOUD)=="restored","restore mission state")
	var restored := loaded(b)
	check(restored != null,"cold reopen")
	if restored:
		b.book = restored
		check(sync_of(b)=="synced" and cloud.writes==1,"reopening must not change cloud checksum")
		var cold: Book = restored.mission_book()
		for id in ["3","5","7","10"]:
			cold.confirm(int(id),Book.catalog.levels[id].grants)
		check(cold.state == expected,"progress and bank unchanged after reconnect")
	for phone in devices: _remove(phone.profile,true)
	for dir in dirs: _remove(dir,false)
	print("MISSION CLOUD ",failures)
	quit(int(not failures.is_empty()))

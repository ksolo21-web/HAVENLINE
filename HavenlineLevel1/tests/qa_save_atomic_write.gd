extends "res://tests/qa_save_migrations.gd"

class PauseBeforeRename extends Store:
	func _verify_stage(path: String, envelope: String, compressed: bool) -> String:
		var digest := super._verify_stage(path,envelope,compressed)
		if digest.is_empty(): return ""
		var signal_file := FileAccess.open(directory.path_join("qa-stage-ready"),FileAccess.WRITE)
		signal_file.store_string("verified")
		signal_file.close()
		# Parent kills this process. The already-flushed candidate stays inside
		# the dead writer's lock, while the published primary remains readable.
		for i in 600: OS.delay_msec(100)
		return digest

# Simulate an external restore which bypasses the game process's writer claim.
class ReplaceDuringStage extends Store:
	var imported: PackedByteArray
	func _verify_stage(path: String, envelope: String, compressed: bool) -> String:
		var digest := super._verify_stage(path,envelope,compressed)
		var f := FileAccess.open(directory.path_join(PRIMARY),FileAccess.WRITE)
		f.store_buffer(imported)
		f.close()
		return digest

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--stage-child" in args:
		var worker := PauseBeforeRename.new()
		var guard := Store.Profile.new()
		if not guard.configure(args) or not worker.configure(args): quit(2); return
		var book := ledger()
		if worker.load_into(book)!=OK or not book.collect("atomic-child","wood"): quit(3); return
		worker.commit(book)
		quit(4)
		return
	if Profile.isolated(self,get_script().resource_path): return
	if not setup(): return
	var book := ledger()
	var store := cold()
	check(book.collect("atomic-existing","stone") and store.commit(book)==OK,"publish original")
	var original := bytes(Store.PRIMARY)
	var executable := OS.get_executable_path()
	var cmd := PackedStringArray(["-i","HOME="+directory,"XDG_DATA_HOME="+directory.path_join("data"),
		"XDG_CONFIG_HOME="+directory.path_join("config"),"XDG_CACHE_HOME="+directory.path_join("cache"),
		executable,"--headless","--fixed-fps","60","--audio-driver","Dummy","--path",ProjectSettings.globalize_path("res://"),
		"--script",get_script().resource_path,"--",Store.Profile.FLAG+directory,"--stage-child"])
	var pid := OS.create_process("env",cmd)
	var ready := directory.path_join("qa-stage-ready")
	var deadline := Time.get_ticks_msec()+15000
	while pid>0 and not FileAccess.file_exists(ready) and OS.is_process_running(pid) and Time.get_ticks_msec()<deadline:
		OS.delay_msec(20)
	check(pid>0 and FileAccess.file_exists(ready),"child reached verified temp before rename")
	if pid>0:
		check(OS.kill(pid)==OK,"kill only spawned writer")
	var reader := cold()
	var reopened := ledger()
	check(bytes(Store.PRIMARY)==original and reader.load_into(reopened)==OK and reopened.snapshot()==book.snapshot(),"cold reopen retained published revision")
	check(reopened.collect("atomic-next","wood") and reader.commit(reopened)==OK,"adopt dead lock and publish next revision")
	check(bytes(Store.BACKUP)==original and not DirAccess.dir_exists_absolute(directory.path_join(Store.LOCK)),"verified prior bytes retained")
	var conflict := ReplaceDuringStage.new()
	check(conflict.configure([Store.Profile.FLAG+directory]) and conflict.load_into(reopened)==OK,"open concurrent import control")
	var future := v18()
	future.version=19
	conflict.imported=slot(JSON.stringify(future))
	var prior_backup := bytes(Store.BACKUP)
	check(reopened.collect("pending-before-external-import","wood") and conflict.commit(reopened)==ERR_UNAVAILABLE,"refuse newer external import during staging")
	check(bytes(Store.PRIMARY)==conflict.imported and bytes(Store.BACKUP)==prior_backup,"external save and backup untouched")
	finish({"stage":"flushed, verified, child killed before rename","outcome":reader.recovery_outcome})

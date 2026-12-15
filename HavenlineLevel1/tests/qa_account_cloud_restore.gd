extends SceneTree
## B1 (Warden PR #193): a cloud copy staged on a new device can be restored (or
## deliberately skipped) from the Account tab. Device A syncs, a fresh device B
## links the same account, sees the choice, and restores through the real
## FieldSave/migration path. Fake in-process gateway, mock Auth. No network.

const Session := preload("res://account/account_session.gd")
const Replica := preload("res://account/account_replica.gd")
const Store := preload("res://account/account_session_store.gd")
const Config := preload("res://account/account_config.gd")
const Mock := preload("res://tests/support/account_mock_transport.gd")
const Save := preload("res://field_save.gd")
const Dock := preload("res://field_camp_dock.gd")

const OWNER := "11111111-2222-4333-8444-555555555555"
const URL := "https://example-project.supabase.test"
const KEY := "sb_publishable_TEST_ONLY_not_a_key"
const REDIRECT := "com.havenline.levelone://auth/callback"

var failures: Array[String] = []
var checks := 0
var dirs: Array[String] = []
var profiles: Array[String] = []
var devices: Array = []

# Server-side compare-and-swap, as the real gateway/RPC does it.
class Cloud:
	var remote := {"owner":"", "revision":0, "status":"ok"}
	var writes := 0
	func read(_owner, done):
		done.call(remote.duplicate(true))
	func compare_exchange(owner, version, data, done):
		if remote.revision != version or owner != remote.owner:
			done.call({"status":"conflict", "owner":owner, "revision":remote.revision})
			return
		writes += 1
		remote.merge({"payload":data.payload, "checksum":data.checksum, "status":"ok"}, true)
		remote.revision += 1
		done.call(remote.duplicate(true))

class StubWorld:
	var inventory
	var field_save
	var persist_requested := true
	var persist_blocked := false
	var flushes := 0
	func flush_saves() -> void:
		flushes += 1
	func get_tree():
		return null

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

func result_of(callable: Callable) -> Dictionary:
	var box := {}
	callable.call(func(outcome: Dictionary): box.merge(outcome, true))
	return box

func linked_user() -> Dictionary:
	return {"id": OWNER, "is_anonymous": false, "created_at": "2026-12-01T10:00:00Z", "app_metadata": {"providers": ["google"]},
		"identities": [{"provider": "google", "created_at": "2026-12-02T09:30:00Z"}]}

func new_book() -> RefCounted:
	var book := Save.Inventory.new()
	book.configure(Save.Progress.Levels.campaign_offers())
	return book

# One phone: its own encrypted account store, its own guarded save profile.
func device(cloud: Cloud, name: String) -> Dictionary:
	var dir := "user://cloud-restore-%s-%d-%d" % [name, Time.get_ticks_usec(), randi()]
	dirs.append(dir)
	var store := Store.new(dir)
	store.key_override = "suite-only-key-" + name + str(randi())
	var cfg := Config.load_config({"supabase_url": URL, "anon_key": KEY, "redirect_uri": REDIRECT, "google_link_enabled": true})
	var mock := Mock.new()
	mock.route("POST /auth/v1/signup", Mock.ok(200, {"access_token":"a-" + name, "refresh_token":"r-" + name, "expires_in":3600, "token_type":"bearer", "user":linked_user()}))
	var account := Session.new(cfg, mock, store)
	account.clock = func() -> int: return 1_800_000_000
	account.replica_adapter = cloud
	check(result_of(account.bootstrap).get("result") == "ready" and account.state() == "linked_google", name + ": linked")
	var profile := "/tmp/havenline-l1-v3-cloudqa-%s-%d-%d" % [name, OS.get_process_id(), Time.get_ticks_usec()]
	profiles.append(profile)
	DirAccess.make_dir_absolute(profile)
	var marker := FileAccess.open(profile.path_join(Save.Profile.SENTINEL), FileAccess.WRITE)
	marker.store_string(Save.Profile.MARK)
	marker.close()
	var save := Save.new()
	check(save.configure(PackedStringArray([Save.Profile.FLAG + profile])), name + ": guarded profile")
	var book := new_book()
	var phone := {"name":name, "account":account, "store":store, "replica":Replica.new(account, cloud), "save":save, "book":book, "profile":profile}
	devices.append(phone)
	return phone

func sync_of(phone: Dictionary) -> String:
	return result_of(func(done): phone.replica.sync(phone.book, done)).get("result", "")

func resolve_of(phone: Dictionary, choice: String, apply = null) -> String:
	var save = phone.save
	var costs: Dictionary = phone.book.configured_costs
	var writer: Callable = apply if apply != null else func(state: Dictionary) -> bool: return Replica.commit_to_save(save, costs, state)
	return result_of(func(done): phone.replica.resolve(phone.book, choice, writer, done)).get("result", "")

func saved_sha(phone: Dictionary) -> String:
	return FileAccess.get_sha256(phone.profile.path_join(Save.PRIMARY))

func loaded(phone: Dictionary) -> RefCounted:
	var reader := Save.new()
	var book := new_book()
	if not reader.configure(PackedStringArray([Save.Profile.FLAG + phone.profile])) or reader.load_into(book) != OK: return null
	return book

func progress(book, tokens: Array) -> void:
	for token in tokens: book.collect(token, "wood")

func run() -> void:
	var cloud := Cloud.new()
	cloud.remote.owner = OWNER

	# Device A earns progress and syncs it.
	var a := device(cloud, "a")
	progress(a.book, ["a-wood-1", "a-wood-2", "a-wood-3"])
	check(sync_of(a) == "synced" and cloud.remote.revision == 1 and cloud.writes == 1, "A: first sync uploads revision 1")
	var a_state: Dictionary = a.book.snapshot()

	# Fresh device B (already holds an untouched save) links the same account.
	var b := device(cloud, "b")
	check(b.save.commit(b.book) == OK, "B: local save exists")
	var b_sha := saved_sha(b)
	var b_before: Dictionary = b.book.snapshot()
	check(sync_of(b) == "conflict" and cloud.writes == 1, "B: first sync stages the cloud copy, uploads nothing")
	check(b.replica.pending_choice(OWNER) == 1 and saved_sha(b) == b_sha and b.book.snapshot() == b_before, "B: choice pending, local untouched")
	check(sync_of(b) == "conflict" and b.replica.staged_revisions(OWNER) == [1] and cloud.writes == 1, "B: repeat sync does not pile up staged files")

	# The Account tab offers the real choice.
	var shared_before = Session._shared
	Session.reset_shared(b.account)
	var dock := Dock.new()
	var world := StubWorld.new()
	world.inventory = b.book
	world.field_save = b.save
	dock.world = world
	dock.replica = b.replica
	var ids: Array = dock._account_entries(b.account).map(func(row): return row[1])
	check("account_restore_cloud" in ids and "account_keep_device" in ids and "account_sync" not in ids and ids.back() == "accessibility", "prompt has restore and keep controls instead of Sync")
	check(dock._cloud_choice_pending(b.account), "dock sees pending choice")

	# Choosing the cloud copy restores A's progress through FieldSave.
	dock.choose("account_restore_cloud")
	check(dock.account_notice == "Cloud progress restored.", "restore reported: " + dock.account_notice)
	check(world.flushes == 1 and world.persist_requested == false, "running camp flushed then frozen before reload")
	var restored := loaded(b)
	check(restored != null and restored.snapshot() == a_state, "B: on-disk save is A's progress")
	check(restored != null and restored.collected.has("a-wood-2") and not b_before.collected.has("a-wood-2"), "B: progress actually differs from before")
	var backup: Dictionary = b.store._read(b.replica._record(OWNER, "pre-restore"))
	check(backup.get("payload") == Replica.packet(b_before).payload, "B: this device's old progress backed up first")
	check(FileAccess.file_exists(b.profile.path_join(Save.BACKUP)), "B: FieldSave kept the previous primary as .bak")
	check(b.replica.pending_choice(OWNER) == 0 and b.store._read(b.replica._record(OWNER, "base")).get("revision") == 1, "B: staged copy consumed, base is revision 1")
	check(dock._account_entries(b.account).map(func(row): return row[1]).has("account_sync"), "prompt gone, Sync back")
	# Restart: the reloaded camp syncs cleanly and does not clobber or conflict.
	b.book = restored
	check(sync_of(b) == "synced" and cloud.writes == 1 and cloud.remote.revision == 1, "B: next sync is clean, no upload")
	check(sync_of(a) == "synced" and cloud.writes == 1, "A: unaffected")
	# The dock's unparented widgets are plain nodes: free them so the run exits leak-free.
	for widget in [dock.nav, dock.build, dock.pack_button, dock.sheet, dock.title, dock.subtitle, dock.close, dock.actions, dock.build_panel, dock.build_caption, dock.build_icon]:
		widget.free()
	dock.free()
	Session.reset_shared(shared_before)

	# Keep this device: B-like device C with its own progress. Cloud is replaced only by the next sync.
	var c := device(cloud, "c")
	progress(c.book, ["c-wood-1"])
	check(c.save.commit(c.book) == OK, "C: local save exists")
	var c_sha := saved_sha(c)
	check(sync_of(c) == "conflict" and c.replica.pending_choice(OWNER) == 1, "C: conflict staged")
	check(resolve_of(c, Replica.KEEP_DEVICE) == "kept_device", "C: keep this device")
	check(saved_sha(c) == c_sha and c.replica.pending_choice(OWNER) == 0 and cloud.writes == 1, "C: save untouched, nothing uploaded yet")
	check(c.store._read(c.replica._record(OWNER, "cloud-kept")).get("revision") == 1, "C: cloud copy archived locally")
	check(sync_of(c) == "synced" and cloud.writes == 2 and cloud.remote.revision == 2, "C: next sync deliberately replaces the cloud copy")
	check(sync_of(c) == "synced" and cloud.writes == 2, "C: then stable")
	var c_state: Dictionary = c.book.snapshot()

	# Revision mismatch: the cloud moved on after staging, so the staged copy is refused.
	var d := device(cloud, "d")
	var d_sha := saved_sha(d)
	check(d.save.commit(d.book) == OK, "D: local save exists")
	d_sha = saved_sha(d)
	check(sync_of(d) == "conflict" and d.replica.pending_choice(OWNER) == 2, "D: revision 2 staged")
	progress(c.book, ["c-wood-2"])
	check(sync_of(c) == "synced" and cloud.remote.revision == 3, "C advances the cloud to revision 3")
	check(resolve_of(d, Replica.CLOUD) == "stale_remote", "D: staged revision no longer matches the server, refused")
	check(saved_sha(d) == d_sha and d.replica.pending_choice(OWNER) == 0, "D: save untouched, stale copy dropped")
	check(sync_of(d) == "conflict" and d.replica.staged_revisions(OWNER) == [3], "D: next sync stages the current revision")
	check(resolve_of(d, Replica.CLOUD) == "restored" and loaded(d).snapshot() == c.book.snapshot(), "D: restore now succeeds with the current copy")
	check(c_state != c.book.snapshot(), "sanity: C really advanced")

	# Corrupt, tampered and mislabeled staged files are refused without touching the save.
	var e := device(cloud, "e")
	check(e.save.commit(e.book) == OK, "E: local save exists")
	var e_sha := saved_sha(e)
	check(sync_of(e) == "conflict" and e.replica.pending_choice(OWNER) == 3, "E: revision 3 staged")
	var staged_name: String = e.replica._record(OWNER, "remote-3")
	var good: Dictionary = e.store._read(staged_name)
	var tampered := good.duplicate()
	tampered.payload = String(good.payload) + " "
	check(e.store._write(staged_name, tampered) and resolve_of(e, Replica.CLOUD) == "invalid_staged", "E: payload/checksum mismatch refused")
	check(saved_sha(e) == e_sha and e.replica.pending_choice(OWNER) == 0, "E: save untouched, bad file dropped")
	var other := new_book()
	progress(other, ["elsewhere"])
	var forged := Replica.packet(other.snapshot())
	forged.merge({"owner":OWNER, "status":"ok", "revision":3})
	check(sync_of(e) == "conflict" and e.store._write(staged_name, forged) and resolve_of(e, Replica.CLOUD) == "invalid_staged", "E: self-consistent but different from the server refused")
	check(sync_of(e) == "conflict" and e.store._write(staged_name, good.merged({"revision":2}, true)) and resolve_of(e, Replica.CLOUD) == "invalid_staged", "E: file revision label must match its record")
	check(sync_of(e) == "conflict" and e.store._write(staged_name, good.merged({"owner":"99999999-8888-4777-8666-555555555555"}, true)) and resolve_of(e, Replica.CLOUD) == "invalid_staged", "E: other owner's record refused")
	var garbage := FileAccess.open(e.store.directory.path_join(staged_name), FileAccess.WRITE)
	garbage.store_string("not an encrypted record")
	garbage.close()
	check(sync_of(e) == "conflict" and resolve_of(e, Replica.CLOUD) == "restored", "E: a fresh sync heals and restores")
	check(saved_sha(e) != e_sha, "E: only then does the save change")

	# Apply failure, bad inputs, nothing staged, no session.
	var f := device(cloud, "f")
	check(f.save.commit(f.book) == OK, "F: local save exists")
	var f_sha := saved_sha(f)
	check(resolve_of(f, Replica.CLOUD) == "nothing_staged", "F: nothing staged")
	check(sync_of(f) == "conflict", "F: staged")
	check(resolve_of(f, Replica.CLOUD, func(_state): return false) == "restore_failed" and f.replica.pending_choice(OWNER) == 3, "F: failing save path leaves choice pending")
	check(saved_sha(f) == f_sha and not f.store._read(f.replica._record(OWNER, "base")).has("revision"), "F: save and base untouched after failure")
	check(resolve_of(f, "merge") == "invalid_choice" and f.replica.pending_choice(OWNER) == 3, "F: unknown choice refused")
	f.account.sign_out()
	check(resolve_of(f, Replica.CLOUD) == "offline" and saved_sha(f) == f_sha, "F: signed out cannot restore")

	for phone in devices: _remove(phone.profile, true)
	for dir in dirs: _remove(dir, false)
	print("ACCOUNT_CLOUD_RESTORE checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(int(not failures.is_empty()))

func _remove(dir: String, recursive: bool) -> void:
	if not DirAccess.dir_exists_absolute(dir): return
	for name in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(name))
	if recursive:
		for sub in DirAccess.get_directories_at(dir): _remove(dir.path_join(sub), true)
	DirAccess.remove_absolute(dir)

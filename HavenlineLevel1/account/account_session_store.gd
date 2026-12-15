extends RefCounted
## Encrypted local session store. Tokens live only in an AES file under
## user://account, never in game-state or save files and never in logs.
##
## Key source:
## - "android_keystore": a 32-byte secret wrapped by a non-exportable Android
##   Keystore AES key (com.godot.game.HavenlineSecureStore, shipped only with
##   the OAuth Gradle preset's havenline_auth_bridge feature).
## - "install_fallback": SHA-256 of the device ID and a per-install random
##   salt. This is obfuscation, not hardware protection, so Google linking is
##   refused on Android when this is the only source.

const Http := preload("res://account/account_http.gd")
const BRIDGE_FEATURE := "havenline_auth_bridge"
const BRIDGE_CLASS := "com.godot.game.HavenlineSecureStore"
const SESSION_FILE := "session.bin"
const FLOW_FILE := "flow.bin"
const SALT_FILE := "salt.bin"
const PREVIOUS_FILE := "previous_session.bin"
const DELETION_FILE := "deletion_attempt.bin"
const FORMAT := 1

var directory := "user://account"
var backing := ""
var _passphrase := ""
## Tests may inject a fixed key source; production leaves it empty.
var key_override := ""

func _init(dir := "user://account") -> void:
	directory = dir

func _key() -> String:
	if not _passphrase.is_empty(): return _passphrase
	if not key_override.is_empty():
		backing = "test_override"
		_passphrase = key_override
		return _passphrase
	var bridged := _bridge_secret()
	if not bridged.is_empty():
		backing = "android_keystore"
		_passphrase = bridged
		return _passphrase
	backing = "install_fallback"
	_passphrase = (OS.get_unique_id() + ":" + _install_salt() + ":havenline-session-v1").sha256_text()
	return _passphrase

func hardware_backed() -> bool:
	_key()
	return backing == "android_keystore"

## Linking is allowed off-device (desktop QA) or with a Keystore-backed key.
func linking_allowed() -> bool:
	return OS.get_name() != "Android" or hardware_backed()

func _bridge_secret() -> String:
	if not OS.has_feature(BRIDGE_FEATURE): return ""
	if not Engine.has_singleton("AndroidRuntime") or not Engine.has_singleton("JavaClassWrapper"): return ""
	var bridge = Engine.get_singleton("JavaClassWrapper").wrap(BRIDGE_CLASS)
	var activity = Engine.get_singleton("AndroidRuntime").getActivity()
	if bridge == null or activity == null: return ""
	var secret: Variant = bridge.sessionKey(activity)
	return String(secret) if secret is String and String(secret).length() >= 32 else ""

func _ensure_dir() -> bool:
	return DirAccess.make_dir_recursive_absolute(directory) == OK

func _install_salt() -> String:
	var path := directory.path_join(SALT_FILE)
	if FileAccess.file_exists(path):
		var existing := FileAccess.get_file_as_string(path).strip_edges()
		if existing.length() >= 32: return existing
	if not _ensure_dir(): return ""
	var salt := Marshalls.raw_to_base64(Crypto.new().generate_random_bytes(32))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return ""
	file.store_string(salt)
	file.close()
	return salt

func _write(name: String, data: Dictionary) -> bool:
	if not _ensure_dir(): return false
	var key := _key()
	var final := directory.path_join(name)
	var temp := final + ".next"
	var file := FileAccess.open_encrypted_with_pass(temp, FileAccess.WRITE, key)
	if file == null: return false
	file.store_string(JSON.stringify({"format": FORMAT, "data": data}))
	file.close()
	return DirAccess.rename_absolute(temp, final) == OK

func _read(name: String) -> Dictionary:
	var path := directory.path_join(name)
	if not FileAccess.file_exists(path): return {}
	var file := FileAccess.open_encrypted_with_pass(path, FileAccess.READ, _key())
	if file == null: return {}
	var parsed: Variant = Http.parse_json(file.get_as_text())
	file.close()
	if parsed is Dictionary and int(parsed.get("format", 0)) == FORMAT and parsed.get("data") is Dictionary:
		return parsed.data
	return {}

func _erase(name: String) -> void:
	var path := directory.path_join(name)
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)

func save_session(session: Dictionary) -> bool:
	return _write(SESSION_FILE, session)

func load_session() -> Dictionary:
	return _read(SESSION_FILE)

func clear_session() -> void:
	_erase(SESSION_FILE)

## One outstanding OAuth transaction, kept only for process-death recovery.
func save_flow(flow: Dictionary) -> bool:
	return _write(FLOW_FILE, flow)

func load_flow() -> Dictionary:
	return _read(FLOW_FILE)

func clear_flow() -> void:
	_erase(FLOW_FILE)

## True if any stored file would leak a token as plain text (test probe).
func save_previous(session: Dictionary) -> bool:
	return _write(PREVIOUS_FILE, session)

func load_previous() -> Dictionary:
	return _read(PREVIOUS_FILE)

func clear_previous() -> void:
	_erase(PREVIOUS_FILE)

## A delete request left this device for `user_id`. If its reply was lost the
## server may already have removed the account (see AccountSession).
func mark_deletion(user_id: String) -> bool:
	return _write(DELETION_FILE, {"user_id": user_id})

func deletion_pending() -> String:
	return String(_read(DELETION_FILE).get("user_id", ""))

func clear_deletion() -> void:
	_erase(DELETION_FILE)

func plaintext_contains(needle: String) -> bool:
	for name in [SESSION_FILE, FLOW_FILE, PREVIOUS_FILE]:
		var path := directory.path_join(name)
		if FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).get_string_from_ascii().contains(needle):
			return true
	return false

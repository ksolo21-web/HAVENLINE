extends RefCounted
## Offline contract checker only. No RPC transport, account session, or accepted
## save can be obtained from this helper. Not mounted by the game shell.

const CONTRACT_VERSION := 1
const FIXTURE_SCHEMA := 18
const SAFE_JSON_INTEGER := 9007199254740991
enum Intent { ENSURE_PROFILE, READ_SAVE, WRITE_SAVE, SERVER_NOW, DELETE_SELF, HEALTH }
const RPC_NAMES := [
	"public.ensure_player_profile",
	"public.read_cloud_save",
	"public.write_cloud_save",
	"public.server_now",
	"public.delete_my_havenline_account",
	"public.health_check",
]
const WRITE_KEYS := [
	"p_request_id", "p_expected_revision", "p_schema_version",
	"p_sim_tick", "p_device_id", "p_payload",
]
const UUID_FORMAT := "^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$"
const NIL_UUID := "00000000-0000-0000-0000-000000000000"

static func inspect(intent: int, args: Dictionary, bound_epoch: int, request_epoch: int) -> Dictionary:
	if not OS.is_debug_build():
		return _denied("fixture_unavailable")
	if bound_epoch <= 0 or request_epoch != bound_epoch:
		return _denied("unverified_epoch")
	if intent < 0 or intent >= RPC_NAMES.size():
		return _denied("unknown_intent")
	match intent:
		Intent.WRITE_SAVE:
			if not _valid_write(args):
				return _denied("invalid_write_fixture")
		Intent.DELETE_SELF:
			if args.size() != 1 or typeof(args.get("p_confirm")) != TYPE_BOOL or not args["p_confirm"]:
				return _denied("explicit_self_confirmation_required")
		_:
			if not args.is_empty():
				return _denied("unexpected_argument")
	return {
		"shape_valid": true,
		"fixture_only": true,
		"dispatch_allowed": false,
		"name": RPC_NAMES[intent],
		"no_cache": intent == Intent.SERVER_NOW,
		"background_poll": false,
	}

static func _denied(reason: String) -> Dictionary:
	return {"shape_valid": false, "fixture_only": true, "dispatch_allowed": false, "reason": reason}

static func _valid_write(args: Dictionary) -> bool:
	if args.size() != WRITE_KEYS.size():
		return false
	for field: String in WRITE_KEYS:
		if not args.has(field):
			return false
	if not _is_uuid(args.p_request_id) or not _is_uuid(args.p_device_id):
		return false
	if not _is_nonnegative_integer(args.p_expected_revision) or not _is_nonnegative_integer(args.p_sim_tick):
		return false
	if typeof(args.p_schema_version) != TYPE_INT or args.p_schema_version != FIXTURE_SCHEMA:
		return false
	# Only these synthetic fields exist in version 1 of this fixture. A must
	# provide a reviewed serializer/schema before real saves can be admitted.
	var payload: Variant = args.p_payload
	if typeof(payload) != TYPE_DICTIONARY or payload.size() != 2:
		return false
	return _is_nonnegative_integer(payload.get("fixture_progress")) and _is_nonnegative_integer(payload.get("fixture_stock"))

static func _is_nonnegative_integer(value: Variant) -> bool:
	return typeof(value) == TYPE_INT and value >= 0 and value <= SAFE_JSON_INTEGER

static func _is_uuid(value: Variant) -> bool:
	if typeof(value) != TYPE_STRING or value == NIL_UUID or value.length() != 36:
		return false
	var regex := RegEx.create_from_string(UUID_FORMAT)
	return regex.search(value) != null

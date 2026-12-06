extends RefCounted
## Isolated mock projection only. No account identifiers, admin operations, or live grants.

enum Role { PUBLIC, GM, CREATOR }
const SIGNATURES := ["signature_pet_look", "signature_vehicle_paint", "signature_camp_theme"]

var _epoch := 0
var _revision := 0
var _role := Role.PUBLIC
var _active := false


func change_session() -> int:
	_epoch += 1
	_revision = 0
	_role = Role.PUBLIC
	_active = true
	return _epoch


func sign_out() -> void:
	change_session()
	_active = false


func observe_mock_verified_role(epoch: int, revision: int, role: int, fixture_verified: bool) -> bool:
	if not OS.is_debug_build() or not _active or epoch != _epoch or not fixture_verified:
		return false
	if role not in [Role.PUBLIC, Role.GM, Role.CREATOR] or revision < 1 or revision < _revision:
		return false
	if revision == _revision:
		return role == _role
	_revision = revision
	_role = role
	return true


func public_projection() -> Dictionary:
	# The only role-related public field is the authorized Creator title.
	return {"title": "Creator"} if OS.is_debug_build() and _active and _role == Role.CREATOR else {}


func fixture_perks() -> Dictionary:
	var owner := OS.is_debug_build() and _active and _role != Role.PUBLIC
	return {"owner_catalog_preview": owner,
		"signature_slot_previews": SIGNATURES.duplicate() if owner and _role == Role.CREATOR else []}


func preview_signature(requested_slot: String, intended_action: String) -> bool:
	return intended_action == "preview" and requested_slot in fixture_perks().signature_slot_previews

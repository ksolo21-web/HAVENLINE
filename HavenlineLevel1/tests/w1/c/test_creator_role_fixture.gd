extends SceneTree

const Lab = preload("res://w1/store/creator_role_fixture.gd")
const Role = Lab.Role
var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("%s %s" % ["PASS" if ok else "FAIL", label])


func _initialize() -> void:
	var m := Lab.new()
	check(m.public_projection().is_empty() and not m.fixture_perks().owner_catalog_preview, "signed out has no role")
	var first := m.change_session()
	check(not m.observe_mock_verified_role(first, 1, Role.CREATOR, false), "unverified assertion held")
	check(m.public_projection().is_empty(), "unverified role is never public")
	check(m.observe_mock_verified_role(first, 1, Role.PUBLIC, true), "verified ordinary profile")
	check(not m.preview_signature("signature_pet_look", "preview"), "ordinary profile cannot preview signature")
	check(not m.observe_mock_verified_role(first, 1, Role.CREATOR, true), "same revision conflict held")
	check(m.observe_mock_verified_role(first, 2, Role.GM, true), "second owner role verified")
	check(m.fixture_perks().owner_catalog_preview, "second owner has ordinary owner catalog preview")
	check(m.public_projection().is_empty(), "second owner cannot display Creator")
	check(m.fixture_perks().signature_slot_previews.is_empty(), "second owner gets no signature slots")
	check(not m.observe_mock_verified_role(first, 3, 99, true), "unknown role held")
	check(m.observe_mock_verified_role(first, 3, Role.CREATOR, true), "designated role verified")
	check(m.public_projection() == {"title": "Creator"}, "profile/share projection exposes title only")
	for slot in Lab.SIGNATURES:
		check(m.preview_signature(slot, "preview"), "Creator can preview " + slot)
		check(not m.preview_signature(slot, "buy") and not m.preview_signature(slot, "transfer"), "no buy or transfer: " + slot)
	check(not m.preview_signature("unknown", "preview"), "unknown signature denied")
	var slots: Array = m.fixture_perks().signature_slot_previews
	slots.clear()
	check(m.fixture_perks().signature_slot_previews.size() == 3, "returned preview list cannot mutate projection")
	check(m.observe_mock_verified_role(first, 4, Role.PUBLIC, true), "revocation applies at new revision")
	check(m.public_projection().is_empty() and not m.preview_signature("signature_pet_look", "preview"), "revocation clears title and signature")
	check(not m.observe_mock_verified_role(first, 3, Role.CREATOR, true), "stale role cannot undo revocation")
	check(m.observe_mock_verified_role(first, 4, Role.PUBLIC, true), "exact replay leaves role unchanged")
	var second := m.change_session()
	check(second > first and m.public_projection().is_empty(), "account switch clears projection")
	check(not m.observe_mock_verified_role(first, 999, Role.CREATOR, true), "late prior account response held")
	check(m.observe_mock_verified_role(second, 1, Role.CREATOR, true), "new verified session can show Creator")
	m.sign_out()
	check(m.public_projection().is_empty() and not m.fixture_perks().owner_catalog_preview, "sign out removes all projections")
	check(not m.observe_mock_verified_role(second, 2, Role.CREATOR, true), "late signed-out response held")
	print("W1 C CREATOR ROLE: %s (%d/%d checks; isolated projection only)" %
		["FAIL" if failed else "PASS", passed, passed + failed])
	quit(1 if failed else 0)

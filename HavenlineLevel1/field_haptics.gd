extends RefCounted

static func tick(strength: float) -> void:
	strength = preload("res://settings/field_settings.gd").strength(strength)
	if strength<=0.0: return
	if not OS.has_feature("mobile") or DisplayServer.get_name() == "headless": return
	Input.vibrate_handheld(32 if strength > .5 else 18, strength)

extends RefCounted

static func tick(strength: float) -> void:
	if not OS.has_feature("mobile") or DisplayServer.get_name() == "headless": return
	Input.vibrate_handheld(32 if strength > .5 else 18, strength)

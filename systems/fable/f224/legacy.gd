extends RefCounted

# Pass true only for saves independently identified as older than b3b816c8.
static func preserve(flags: Dictionary, verified_legacy: bool) -> void:
	if not verified_legacy or not flags.get("locker_owned", false):
		return
	var level := int(flags.get("lumi", {}).get("level", 1))
	var earned: Array = flags.get("style_earned", [])
	var thresholds := {"swatch:sky": 2, "eye_shape:round": 3, "swatch:white": 5}
	for key: String in thresholds:
		if level >= thresholds[key] and not earned.has(key):
			earned.append(key)
	flags.style_earned = earned

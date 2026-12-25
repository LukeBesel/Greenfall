extends RefCounted
## JSON has no NaN: the engine writes null, and `float(null)` stops the script that loads it, with
## everything after it left out (a crew after its first bad robot, the counters after a bad one).
## So a NaN becomes 0 just before a save is written, and the log says where it was.


## Sets every NaN in `v` to 0, in place. Returns the paths it changed.
static func clean(v: Variant, at: String = "") -> PackedStringArray:
	var out := PackedStringArray()
	_clean(v, at, out)
	if not out.is_empty():
		push_warning("[save] %d numbers were NaN and are saved as 0: %s" % [out.size(), ", ".join(out.slice(0, 8))])
	return out


static func _clean(v: Variant, at: String, out: PackedStringArray) -> void:
	if v is Dictionary:
		for k: Variant in v:
			var x: Variant = v[k]
			match typeof(x):
				TYPE_FLOAT:
					if is_nan(x) and not (v as Dictionary).is_read_only():
						v[k] = 0.0
						out.append("%s/%s" % [at, k])
				TYPE_DICTIONARY, TYPE_ARRAY:
					_clean(x, "%s/%s" % [at, k], out)
	elif v is Array:
		for i: int in (v as Array).size():
			var x: Variant = v[i]
			match typeof(x):
				TYPE_FLOAT:
					if is_nan(x) and not (v as Array).is_read_only():
						v[i] = 0.0
						out.append("%s/%d" % [at, i])
				TYPE_DICTIONARY, TYPE_ARRAY:
					_clean(x, "%s/%d" % [at, i], out)


## The same for a save that was written before `clean` was there, or was damaged: every null in `v`
## becomes 0, in place. Only for parts of a save that never hold a null on purpose. Returns how many.
static func fill(v: Variant) -> int:
	var n: int = 0
	if v is Dictionary or v is Array:
		if v.is_read_only():
			return 0
		for k: Variant in (v if v is Dictionary else (v as Array).size()):
			if v[k] == null:
				v[k] = 0.0
				n += 1
			elif v[k] is Dictionary or v[k] is Array:
				n += fill(v[k])
	return n

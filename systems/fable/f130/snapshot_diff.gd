class_name F130SnapshotDiff
extends RefCounted
## [F130] Compares two saves of one world (the dictionaries GameState.to_dict writes).
## Pure: no game state is read. docs/fable/F130.md.

## Keys that are meant to move between two saves and say nothing about the world's content.
const CLOCK_KEYS: PackedStringArray = ["saved_unix"]


## Every leaf of a nested save as "a/b/3" -> value. Whole floats and ints compare equal
## (a save read back from JSON holds floats where the live game holds ints).
static func flat(v: Variant, at: String = "", into: Dictionary = {}) -> Dictionary:
	if v is Dictionary:
		for k: Variant in v:
			flat(v[k], at + "/" + str(k) if at != "" else str(k), into)
		if (v as Dictionary).is_empty():
			into[at] = "{}"
	elif v is Array or v is PackedInt32Array or v is PackedFloat32Array or v is PackedFloat64Array or v is PackedStringArray or v is PackedByteArray:
		var n: int = v.size()
		for i: int in n:
			flat(v[i], at + "/" + str(i), into)
		if n == 0:
			into[at] = "[]"
	elif v is int or v is float:
		into[at] = float(v)
	elif v is bool:
		into[at] = 1.0 if v else 0.0
	else:
		into[at] = str(v)
	return into


## Leaves that differ: [[path, a, b], ...] sorted by path. A missing leaf shows as null.
## Numbers closer than `tol` are equal. Paths that start with a `skip` entry are left out.
static func diff(a: Variant, b: Variant, tol: float = 1e-9, skip: PackedStringArray = CLOCK_KEYS) -> Array:
	var fa: Dictionary = flat(a)
	var fb: Dictionary = flat(b)
	var keys: Dictionary = {}
	for k: String in fa:
		keys[k] = true
	for k: String in fb:
		keys[k] = true
	var names: Array = keys.keys()
	names.sort()
	var out: Array = []
	for k: String in names:
		var skipped := false
		for s: String in skip:
			if k == s or k.begins_with(s + "/"):
				skipped = true
		if skipped:
			continue
		var x: Variant = fa.get(k)
		var y: Variant = fb.get(k)
		if x is float and y is float:
			if absf(float(x) - float(y)) <= tol:
				continue
		elif typeof(x) == typeof(y) and x == y:
			continue
		out.append([k, x, y])
	return out


## The differing leaves counted by their first two path parts ("orbit/crew": 12).
static func by_area(d: Array) -> Dictionary:
	var out: Dictionary = {}
	for e: Array in d:
		var parts: PackedStringArray = str(e[0]).split("/")
		var key: String = parts[0] if parts.size() < 2 else parts[0] + "/" + parts[1]
		out[key] = int(out.get(key, 0)) + 1
	return out


## A number that keeps moving the same way on every trip is drift; one that moved once is an
## event. `series` is one value per return. Returns "steady", "once", "grows" or "shrinks".
static func trend(series: Array, tol: float = 1e-9) -> String:
	var up := 0
	var down := 0
	for i: int in range(1, series.size()):
		var d: float = float(series[i]) - float(series[i - 1])
		if d > tol:
			up += 1
		elif d < -tol:
			down += 1
	var steps: int = series.size() - 1
	if up == 0 and down == 0:
		return "steady"
	if steps >= 2 and up == steps:
		return "grows"
	if steps >= 2 and down == steps:
		return "shrinks"
	return "once" if up + down == 1 else "mixed"

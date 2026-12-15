extends RefCounted
## [F236] What a save means, apart from how it was written.
## canonical() gives one text for a save whatever the order of its keys and whether whole numbers
## were stored as ints or floats. facts() reduces a save to what a player owns and has done, with
## lists that have no order of their own sorted. drift() compares two sets of facts.
## Pure: reads no game state. docs/fable/F236.md.

## Lists whose order carries meaning and must not be sorted when compared.
const ORDERED: PackedStringArray = ["hubs_flown", "base_levels", "base_built"]


static func _norm(v: Variant) -> Variant:
	if v is Dictionary:
		var keys: Array = (v as Dictionary).keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		var out: Dictionary = {}
		for k: Variant in keys:
			out[str(k)] = _norm(v[k])
		return out
	if v is Array:
		var arr: Array = []
		for x: Variant in v:
			arr.append(_norm(x))
		return arr
	if v is int or v is float:
		return float(v)
	if v is bool or v is String or v == null:
		return v
	return str(v)


## One text per meaning: keys sorted at every depth, every number a float.
static func canonical(v: Variant) -> String:
	return JSON.stringify(_norm(v), "", true, true)


static func fingerprint(v: Variant) -> String:
	return canonical(v).md5_text()


## The same save with the keys of every dictionary in another order (for testing the above).
static func shuffled(v: Variant, rng: RandomNumberGenerator) -> Variant:
	if v is Dictionary:
		var keys: Array = (v as Dictionary).keys()
		for i: int in range(keys.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var t: Variant = keys[i]
			keys[i] = keys[j]
			keys[j] = t
		var out: Dictionary = {}
		for k: Variant in keys:
			out[k] = shuffled(v[k], rng)
		return out
	if v is Array:
		var arr: Array = []
		for x: Variant in v:
			arr.append(shuffled(x, rng))
		return arr
	return v


static func _amount(c: Variant) -> float:
	if c is Array and (c as Array).size() == 2:
		return float(c[0]) * pow(10.0, float(c[1]))
	return float(c) if (c is int or c is float) else 0.0


static func _robots(v: Variant, into: Array) -> void:
	if v is Dictionary:
		var d: Dictionary = v
		if d.has("type") and d.has("tier") and (d.has("role") or d.has("name")):
			into.append("%s/%d/%s" % [str(d["type"]), int(d["tier"]), str(d.get("role", ""))])
		for k: Variant in d:
			if d[k] is Dictionary or d[k] is Array:
				_robots(d[k], into)
	elif v is Array:
		for x: Variant in v:
			if x is Dictionary or x is Array:
				_robots(x, into)


static func _sorted_strings(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x: Variant in v:
			out.append(str(int(x)) if (x is float and float(x) == floorf(float(x))) else str(x))
	elif v is Dictionary:
		for k: Variant in v:
			out.append(str(k))
	out.sort()
	return out


## What the player owns and has done. Every value is a number, a text or a list of them.
static func facts(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var cur: Dictionary = d.get("currencies", {}) if d.get("currencies") is Dictionary else {}
	# Parts are shown whole; the fraction is carried out of sight in flags.whole_carry and is
	# still the player's, so the wallet here is the balance plus that carry.
	var carry: Variant = (d.get("flags", {}) as Dictionary).get("whole_carry") if d.get("flags") is Dictionary else null
	for k: Variant in cur:
		out["wallet/" + str(k)] = _amount(cur[k]) + (float((carry as Dictionary).get(str(k), 0.0)) if carry is Dictionary else 0.0)
	var ups: Dictionary = d.get("upgrades", {}) if d.get("upgrades") is Dictionary else {}
	for k: Variant in ups:
		if int(ups[k]) != 0:
			out["upgrade/" + str(k)] = float(ups[k])
	var flags: Dictionary = d.get("flags", {}) if d.get("flags") is Dictionary else {}
	var orbit: Dictionary = d.get("orbit", {}) if d.get("orbit") is Dictionary else {}
	var stats: Dictionary = d.get("stats", {}) if d.get("stats") is Dictionary else {}
	var robots: Array = []
	_robots(orbit, robots)
	_robots(d.get("world"), robots)
	_robots(d.get("districts"), robots)
	_robots(flags.get("late_start_robots"), robots)
	robots.sort()
	out["robots"] = robots
	var crew: Dictionary = orbit.get("robots", {}) if orbit.get("robots") is Dictionary else {}
	var load := 0.0
	for r: Variant in crew.get("robots", []):
		if r is Dictionary:
			load += float((r as Dictionary).get("hopper", 0.0))
	out["robot_load"] = load
	var bale_value := 0.0
	for b: Variant in crew.get("bales", []):
		if b is Dictionary:
			bale_value += float((b as Dictionary).get("value", 0.0))
	out["bales"] = float((crew.get("bales", []) as Array).size())
	out["bale_value"] = bale_value
	out["crew_cashed"] = float(crew.get("cashed", 0.0))
	var zones: Dictionary = crew.get("zones", {}) if crew.get("zones") is Dictionary else {}
	for role: Variant in zones:
		out["zone/" + str(role)] = _sorted_strings(zones[role])
	var ss: Dictionary = orbit.get("site_state", {}) if orbit.get("site_state") is Dictionary else {}
	out["base_built"] = _norm(ss.get("built", []))
	out["base_levels"] = _norm(ss.get("levels", []))
	out["hubs_flown"] = _norm(orbit.get("hubs_flown", []))
	out["rocket_site"] = float(orbit.get("rocket_site", -1))
	out["rocket_owned"] = bool(orbit.get("rocket_owned", false))
	out["story_step"] = float(flags.get("objective_step", -1))
	out["goals_done"] = _sorted_strings(flags.get("goals_done", []))
	out["achievements"] = _sorted_strings(flags.get("achievements", {}))
	out["codex"] = _sorted_strings(flags.get("codex", []))
	out["treasures"] = _sorted_strings(flags.get("treasures", []))
	out["trinkets"] = _sorted_strings(flags.get("trinkets", []))
	out["shards"] = _sorted_strings(flags.get("shards_found", []))
	out["landing_claim_id"] = float(flags.get("landing_claim_id", 0))
	for k: String in ["hubs_seen", "planet_flights", "planets_visited", "cubes_earned_total", "remote_cubes", "time_played", "drive_upgrades"]:
		if stats.has(k):
			out["stat/" + k] = _amount(stats[k])
	var rs: Variant = flags.get("research")
	if rs is Dictionary:
		out["research_done"] = _sorted_strings((rs as Dictionary).get("done", []))
	return out


## Facts that differ: [[name, before, after], ...] sorted by name. `allowed` names (or name
## prefixes ending in "/") are left out. Numbers closer than `tol` (relative) are equal.
static func drift(before: Dictionary, after: Dictionary, allowed: PackedStringArray = [], tol: float = 1e-9) -> Array:
	var names: Dictionary = {}
	for k: String in before:
		names[k] = true
	for k: String in after:
		names[k] = true
	var keys: Array = names.keys()
	keys.sort()
	var out: Array = []
	for k: String in keys:
		var skip := false
		for a: String in allowed:
			if k == a or (a.ends_with("/") and k.begins_with(a)):
				skip = true
		if skip:
			continue
		var x: Variant = before.get(k)
		var y: Variant = after.get(k)
		if (x is float or x is int) and (y is float or y is int):
			if absf(float(x) - float(y)) <= tol * maxf(1.0, maxf(absf(float(x)), absf(float(y)))):
				continue
		elif typeof(x) == typeof(y) and x == y:
			continue
		elif x == null and (y is Array and (y as Array).is_empty()):
			continue
		elif y == null and (x is Array and (x as Array).is_empty()):
			continue
		out.append([k, x, y])
	return out

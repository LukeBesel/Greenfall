extends RefCounted
## F161 prototype. A loss detector for save transfers: it compares the player's CHOICES in two
## or more copies of a save, not their bytes or their time stamps.
##
## A choice is something the player did that only ever grows in honest play, so a copy that
## has less of it than another copy has lost it:
##   flag:<k>       a flag that is set (true, or a number that only rises such as rocket_tier)
##   upgrade:<k>    an upgrade level
##   stat:<k>       a lifetime counter (time_played, cubes earned, hexes cleaned ...)
##   heirloom:<k>   a Cradle heirloom level            (profile.save)
##   world:<seed>   a world on the profile's list      (profile.save)
##   starseeds_total, unlocked                          (profile.save)
## Wallets (currencies, parts, starseeds) are left out on purpose: spending lowers them, so a
## lower number is not a loss. Text such as the profile's name is compared as "differs".
##
## `diverged(a, b)` says what each copy has that the other lacks. When both lists are non-empty
## the two copies are two branches of play (disjoint unlocks) and NO whole-file choice between
## them is free of loss, whatever their time stamps say.
## `lost(inputs, outcome)` lists the choices that some input had and the outcome does not.
## `find(key, value, places)` says in which other files a lost choice can still be found.
##
## Not wired into the game. docs/fable/F161.md has the integration diff.

const SKIP_STATS: Array[String] = ["welcome_backs", "offline_best_s"]


static func choices(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if d.is_empty():
		return out
	if d.has("worlds"):  # a Cradle profile
		for k: String in (d.get("heirlooms", {}) as Dictionary):
			_num(out, "heirloom:" + k, d["heirlooms"][k])
		for w: Variant in d.get("worlds", []):
			if w is Dictionary:
				out["world:%s/slot %d" % [str((w as Dictionary).get("seed", "?")), int((w as Dictionary).get("slot", 0))]] = 1.0
		_num(out, "starseeds_total", d.get("starseeds_total", 0.0))
		if bool(d.get("unlocked", false)):
			out["unlocked"] = 1.0
		if str(d.get("name", "")) != "":
			out["text:name"] = str(d["name"])
		return out
	var flags: Dictionary = d.get("flags", {})
	for k: String in flags:
		var v: Variant = flags[k]
		if v is bool:
			if v:
				out["flag:" + k] = 1.0
		elif v is float or v is int:
			_num(out, "flag:" + k, v)
		elif v is String and v != "":
			out["text:flag:" + k] = v
		elif (v is Array or v is Dictionary) and not v.is_empty():
			out["flag:%s (size)" % k] = float(v.size())
	var ups: Dictionary = d.get("upgrades", {})
	for k: String in ups:
		_num(out, "upgrade:" + k, ups[k])
	var stats: Dictionary = d.get("stats", {})
	for k: String in stats:
		if not (k in SKIP_STATS):
			_num(out, "stat:" + k, stats[k])
	return out


static func _num(out: Dictionary, key: String, v: Variant) -> void:
	if (v is float or v is int) and float(v) > 0.0:
		out[key] = float(v)


## {only_a: {key: [a, b]}, only_b: {...}}: what each copy has more of than the other.
static func diverged(a: Dictionary, b: Dictionary) -> Dictionary:
	var ca: Dictionary = choices(a)
	var cb: Dictionary = choices(b)
	return {"only_a": _more(ca, cb), "only_b": _more(cb, ca)}


static func _more(x: Dictionary, y: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: String in x:
		if k.begins_with("text:"):
			if y.has(k) and str(y[k]) != str(x[k]):
				out[k] = [x[k], y[k]]
			elif not y.has(k):
				out[k] = [x[k], ""]
		elif float(x[k]) > float(y.get(k, 0.0)) + 1e-9:
			out[k] = [x[k], y.get(k, 0.0)]
	return out


## True when the two copies are branches: each has a choice the other lacks.
static func is_fork(a: Dictionary, b: Dictionary) -> bool:
	var dv: Dictionary = diverged(a, b)
	return not (dv["only_a"] as Dictionary).is_empty() and not (dv["only_b"] as Dictionary).is_empty()


## Choices some input had and `outcome` has less of: {key: [best input value, outcome value]}.
## Text is not counted (a rename is a choice replaced, not lost progress).
static func lost(inputs: Array, outcome: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for d: Variant in inputs:
		var c: Dictionary = choices(d)
		for k: String in c:
			if not k.begins_with("text:") and float(c[k]) > float(best.get(k, 0.0)):
				best[k] = c[k]
	var out: Dictionary = {}
	var co: Dictionary = choices(outcome)
	for k: String in best:
		if float(best[k]) > float(co.get(k, 0.0)) + 1e-9:
			out[k] = [best[k], co.get(k, 0.0)]
	return out


## Which of `places` ({label: save dictionary}) still hold `key` at `value` or more.
static func find(key: String, value: float, places: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for label: String in places:
		if float(choices(places[label]).get(key, 0.0)) >= value - 1e-9:
			out.append(label)
	out.sort()
	return out


## Worlds on a profile's list whose slot file is missing, and slot files no world points to.
## `slots` is the list of slot numbers that have a save file next to the profile.
static func lineage_faults(profile: Dictionary, slots: Array) -> Array[String]:
	var out: Array[String] = []
	var listed: Dictionary = {}
	for w: Variant in profile.get("worlds", []):
		if w is Dictionary:
			listed[int((w as Dictionary).get("slot", 0))] = true
	for s: Variant in slots:
		if not listed.has(int(s)) and int(s) != CradleMode.LEGACY_CHALLENGE_SLOT:
			out.append("slot_%d.save has no world on the profile's list" % int(s))
	return out

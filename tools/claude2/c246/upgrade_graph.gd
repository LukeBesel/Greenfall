extends RefCounted
## C246-C250 harness: the upgrade interaction graph.
## - sources(): every additive or multiplicative effect on a stat, read from the raw data files
##   (never through Economy), with the layer Economy.stat applies it in.
## - consumers(): production .gd lines that read a stat (static scan of the source tree).
## - reference(): an independent re-statement of Economy.stat's composition from raw JSON, used as
##   the differential oracle (tests/test_c2_246.gd forces the same context onto the live game).
## - alt(): the same value under a different order of application (C247).
## Nothing here writes game state except apply_ctx(), which the test undoes with restore().

const LAYERS: Array[String] = ["1 upgrade add", "2 upgrade mul", "3 research add", "4 research mul",
	"5 heirloom mul", "6 world modifier mul", "7 decor / nursery mul", "8 design / pet mul", "9 hub boost mul",
	"10 robot tier mul", "11 part rarity mul"]
const SCAN_SKIP: Array[String] = ["addons", "tests", "tools", "locale", "screenshots", "docs", "website", "builds", "export"]
const TIER_STATS: Array[String] = ["speed", "scoop_rate", "capacity", "efficiency"]


static var _raw: Dictionary = {}
static var _ups: Array[Dictionary] = []


static func raw(path: String) -> Dictionary:
	if _raw.has(path):
		return _raw[path]
	var f := FileAccess.open(path, FileAccess.READ)
	var v: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
	_raw[path] = v if v is Dictionary else {}
	return _raw[path]


## Upgrade rows as Economy builds them: Lumi's table plus the fleet rows "bot_<type>_<stat>".
static func upgrades() -> Array[Dictionary]:
	if not _ups.is_empty():
		return _ups
	var out: Array[Dictionary] = []
	for u: Dictionary in raw("res://data/upgrades.json").get("upgrades", []):
		out.append(u)
	for r: Dictionary in raw("res://data/robots.json").get("types", []):
		for u: Dictionary in r.get("upgrades", []):
			var d: Dictionary = u.duplicate()
			d["id"] = "bot_%s_%s" % [r["id"], u["stat"]]
			d["stat"] = "%s.%s" % [r["id"], u["stat"]]
			d["robot"] = r["id"]
			out.append(d)
	_ups = out
	return out


static func base(stat_id: String) -> float:
	if "." in stat_id:
		var p: PackedStringArray = stat_id.split(".")
		for r: Dictionary in raw("res://data/robots.json").get("types", []):
			if str(r["id"]) == p[0]:
				return float(r.get("stats", {}).get(p[1], 0.0))
		return 0.0
	return float(raw("res://data/patch.json").get("stats", {}).get(stat_id, 0.0))


static func has_base(stat_id: String) -> bool:
	if "." in stat_id:
		var p: PackedStringArray = stat_id.split(".")
		for r: Dictionary in raw("res://data/robots.json").get("types", []):
			if str(r["id"]) == p[0]:
				return r.get("stats", {}).has(p[1])
		return false
	return raw("res://data/patch.json").get("stats", {}).has(stat_id)


## Every effect edge: {stat, kind, id, mode ("add"|"mul"), amount (per level), max (levels), layer}.
static func sources() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: Dictionary in upgrades():
		var add: bool = str(u["mode"]) == "add"
		out.append({"stat": str(u["stat"]), "kind": "upgrade", "id": str(u["id"]), "mode": "add" if add else "mul",
			"raw_mode": str(u["mode"]), "amount": float(u["amount"]), "max": int(u.get("max_level", -1)),
			"layer": 0 if add else 1, "retired": bool(u.get("retired", false)), "chart": u.has("chart_levels")})
	var rs: Dictionary = raw("res://data/research.json")
	for n: Dictionary in rs.get("nodes", []) + rs.get("story_unlocks", []):
		for e: Dictionary in n.get("effects", []):
			if e.has("stat"):
				var add: bool = str(e.get("mode", "add")) == "add"
				out.append({"stat": str(e["stat"]), "kind": "research", "id": str(n["id"]), "mode": "add" if add else "mul",
					"raw_mode": str(e.get("mode", "add")), "amount": float(e["amount"]), "max": 1, "layer": 2 if add else 3})
	var cr: Dictionary = raw("res://data/cradle.json")
	for h: Dictionary in cr.get("heirlooms", []):
		if str(h.get("stat", "")) != "":
			out.append({"stat": str(h["stat"]), "kind": "heirloom", "id": str(h["id"]), "mode": "mul",
				"amount": float(h.get("per_level", 0.0)), "max": int(h.get("max", 5)), "layer": 4})
	for m: Dictionary in cr.get("modifiers", []):
		for s: String in (m.get("stats", {}) as Dictionary):
			out.append({"stat": s, "kind": "world modifier", "id": str(m["id"]), "mode": "mul",
				"amount": float(m["stats"][s]) - 1.0, "max": 1, "layer": 5})
	var dc: Dictionary = raw("res://data/decor.json")
	out.append({"stat": "plant_growth", "kind": "decor charm", "id": "decor_charm", "mode": "mul",
		"amount": float(dc.get("charm_cap", 0.08)), "max": 1, "layer": 6})
	out.append({"stat": "plant_growth", "kind": "nursery", "id": "nursery", "mode": "mul", "amount": 0.01, "max": 6, "layer": 6})
	for d: Dictionary in raw("res://data/designs.json").get("designs", []):
		var b: Dictionary = d.get("buff", {})
		if str(b.get("stat", "")) != "":
			out.append({"stat": str(b["stat"]), "kind": "design", "id": str(d["id"]), "mode": "mul",
				"amount": float(b.get("amount", 0.0)), "max": 1, "layer": 7})
	for s: String in ["scoop_width", "move_speed", "scoop_reach"]:
		out.append({"stat": s, "kind": "pet", "id": "trail_cat", "mode": "mul", "amount": 0.03, "max": 1, "layer": 7})
	out.append({"stat": "*.speed", "kind": "robot design theme", "id": "theme", "mode": "mul", "amount": 0.02, "max": 1, "layer": 7})
	_hub_boosts(raw("res://data/planets.json"), out)
	var tiers: Array = raw("res://data/robots.json").get("tiers", [])
	for st: String in TIER_STATS:
		out.append({"stat": "*." + st, "kind": "robot tier", "id": "Mk I-%d" % tiers.size(), "mode": "mul",
			"amount": float(tiers[-1].get("mult", 1.0)) - 1.0, "max": 1, "layer": 9})
	return out


static func _hub_boosts(o: Variant, out: Array[Dictionary]) -> void:
	if o is Dictionary:
		var bs: Variant = (o as Dictionary).get("boosts")
		if bs is Array:
			for b: Variant in bs:
				if b is Dictionary:
					out.append({"stat": str(b.get("stat", "")), "kind": "hub boost", "id": str(o.get("name", o.get("site", "?"))),
						"mode": "mul", "amount": float(b.get("mult", 1.0)) - 1.0, "max": 1, "layer": 8})
		for k: Variant in (o as Dictionary):
			_hub_boosts(o[k], out)
	elif o is Array:
		for v: Variant in o:
			_hub_boosts(v, out)


static func _gd_files(dir: String, out: PackedStringArray) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub: String in d.get_directories():
		if sub.begins_with(".") or (dir == "res://" and sub in SCAN_SKIP) or sub == "claude2" or sub == "opus" or sub == "fable":
			continue
		_gd_files(dir.path_join(sub), out)
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))


## stat id -> ["file:line", ...] for every production read. Robot-local reads (robots/robot.gd
## stat("x"), Economy.robot_stat(type, "x")) are keyed "*.x".
static func consumers() -> Dictionary:
	var files := PackedStringArray()
	_gd_files("res://", files)
	var pats: Array = []
	for p: Array in [
			["robot_stat\\(\\s*[^,()]+(?:\\([^)]*\\))?[^,]*,\\s*\"([a-z_]+)\"", "*."],
			["(?:Economy\\.|\\b)stat\\(\\s*\"([a-z_.]+)\"", ""],
			["stat_mod\\(\\s*\"([a-z_.]+)\"", ""],
			["Designs\\.(?:mult|apply)\\(\\s*\"([a-z_.*]+)\"", ""],
			["stat\\(\\s*(?:type_id|rid|str\\(u\\[\"type\"\\]\\))\\s*\\+\\s*\"\\.([a-z_]+)\"", "*."]]:
		var re := RegEx.new()
		re.compile(str(p[0]))
		pats.append([re, str(p[1])])
	var out: Dictionary = {}
	for path: String in files:
		var robot_file: bool = path.begins_with("res://robots/robot.gd")
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for i: int in lines.size():
			var line: String = lines[i]
			if line.strip_edges().begins_with("#"):
				continue
			for p: Array in pats:
				for m: RegExMatch in (p[0] as RegEx).search_all(line):
					var sid: String = m.get_string(1)
					var key: String = str(p[1]) + sid
					if str(p[1]) == "" and robot_file and not ("Economy.stat(" in line) and not ("." in sid):
						key = "*." + sid
					if not out.has(key):
						out[key] = []
					var at: String = "%s:%d" % [path.trim_prefix("res://"), i + 1]
					if not (at in out[key]):
						(out[key] as Array).append(at)
	return out


## Does any consumer read `stat_id` (exactly, or through the robot wildcard "*.x")?
static func consumed(stat_id: String, cons: Dictionary) -> bool:
	if cons.has(stat_id):
		return true
	var dot: int = stat_id.find(".")
	return dot >= 0 and cons.has("*" + stat_id.substr(dot))


# --- The reference model ---------------------------------------------------------------------------

## ctx: {levels, research: [ids], heirlooms: {id: lv}, mods: [ids], design, pet (-1 none),
## looks_only, charm, nursery (count), profile (bool: a Cradle profile is loaded)}.
## order: "prod" (as shipped), "research_add_first" (research adds join the upgrade adds before
## any multiplier), "mul_first" (upgrade multipliers scale the base only, adds on top).
static func reference(stat_id: String, ctx: Dictionary, order: String = "prod") -> float:
	var lv: Dictionary = ctx.get("levels", {})
	var b: float = base(stat_id)
	var add: float = 0.0
	var mul: float = 1.0
	for u: Dictionary in upgrades():
		var n: int = int(lv.get(str(u["id"]), 0))
		if str(u["stat"]) != stat_id or n <= 0:
			continue
		if str(u["mode"]) == "add":
			add += float(u["amount"]) * n
		else:
			mul *= 1.0 + float(u["amount"]) * n
	var radd: float = 0.0
	var rmul: float = 1.0
	var rs: Dictionary = raw("res://data/research.json")
	var done: Array = ctx.get("research", [])
	for n: Dictionary in rs.get("nodes", []) + rs.get("story_unlocks", []):
		if not (str(n["id"]) in done):
			continue
		for e: Dictionary in n.get("effects", []):
			if str(e.get("stat", "")) != stat_id:
				continue
			if str(e.get("mode", "add")) == "add":
				radd += float(e["amount"])
			else:
				rmul *= 1.0 + float(e["amount"])
	var v: float
	match order:
		"research_add_first":
			v = (b + add + radd) * mul * rmul
		"mul_first":
			v = (b * mul + add + radd) * rmul
		_:
			v = ((b + add) * mul + radd) * rmul
	var cr: Dictionary = raw("res://data/cradle.json")
	if bool(ctx.get("profile", true)):
		var hl: Dictionary = ctx.get("heirlooms", {})
		for h: Dictionary in cr.get("heirlooms", []):
			if str(h.get("stat", "")) == stat_id:
				v *= 1.0 + float(h.get("per_level", 0.0)) * int(hl.get(str(h["id"]), 0))
		for m: Dictionary in cr.get("modifiers", []):
			if str(m["id"]) in (ctx.get("mods", []) as Array):
				v *= float((m.get("stats", {}) as Dictionary).get(stat_id, 1.0))
	if stat_id == "plant_growth":
		var dc: Dictionary = raw("res://data/decor.json")
		v *= 1.0 + minf(float(ctx.get("charm", 0.0)) * float(dc.get("charm_growth", 0.004)), float(dc.get("charm_cap", 0.08)))
		v *= 1.0 + minf(float(int(ctx.get("nursery", 0))) * 0.01, 0.06)
	if not bool(ctx.get("looks_only", false)):
		for d: Dictionary in raw("res://data/designs.json").get("designs", []):
			if str(d["id"]) != str(ctx.get("design", "")):
				continue
			var s: String = str((d.get("buff", {}) as Dictionary).get("stat", ""))
			if s != "" and (s == stat_id or (s.begins_with("*.") and stat_id.ends_with(s.substr(1)))):
				v *= 1.0 + float(d["buff"].get("amount", 0.0))
		var pet: int = int(ctx.get("pet", -1))
		var pets: Array = ["scoop_width", "move_speed", "scoop_reach", "scoop_width", "scoop_reach", "move_speed",
			"scoop_reach", "scoop_width", "move_speed", "scoop_reach", "move_speed"]
		if pet >= 0 and pet < pets.size() and pets[pet] == stat_id:
			v *= 1.03
	return v


## reference() for a robot: x Mk tier multiplier (speed, scoop_rate, capacity, efficiency).
static func robot_reference(type_id: String, stat_id: String, tier: int, ctx: Dictionary, order: String = "prod") -> float:
	var v: float = reference(type_id + "." + stat_id, ctx, order)
	var tiers: Array = raw("res://data/robots.json").get("tiers", [])
	if stat_id in TIER_STATS and not tiers.is_empty():
		v *= float(tiers[clampi(tier, 0, tiers.size() - 1)].get("mult", 1.0))
	return v


## Forces `ctx` onto the live game (GameState flags / world, the Cradle profile). Returns what
## restore() needs to put everything back.
static func apply_ctx(ctx: Dictionary, gs: Variant, cradle: Variant, research: Variant) -> Dictionary:
	var keep: Dictionary = {"flags": gs.flags, "world": gs.world, "upgrades": gs.upgrades, "profile": cradle.profile,
		"currencies": gs.currencies, "stats": gs.stats, "income": gs._income_log, "sales": gs._crew_sales}
	gs.currencies = {}
	gs.stats = gs.stats.duplicate(true)
	gs._income_log = [] as Array[Vector2]
	gs._crew_sales = [] as Array[Vector2]
	gs.flags = gs.flags.duplicate(true)
	gs.world = gs.world.duplicate(true)
	gs.upgrades = (ctx.get("levels", {}) as Dictionary).duplicate()
	gs.flags["research"] = {"done": (ctx.get("research", []) as Array).duplicate(), "queue": [], "active": {}}
	gs.flags["patch_skin"] = str(ctx.get("design", "aurora"))
	gs.flags["designs_looks_only"] = bool(ctx.get("looks_only", false))
	gs.flags["trail_cat"] = int(ctx.get("pet", -1))
	gs.flags.erase("robot_designs")
	gs.world["decor_charm"] = float(ctx.get("charm", 0.0))
	var kids: Array = []
	for i: int in int(ctx.get("nursery", 0)):
		kids.append("kid%d" % i)
	gs.flags["nursery"] = kids
	if bool(ctx.get("profile", true)):
		var p: Dictionary = cradle.default_profile()
		p["heirlooms"] = (ctx.get("heirlooms", {}) as Dictionary).duplicate()
		(p["worlds"] as Array)[0]["modifiers"] = (ctx.get("mods", []) as Array).duplicate()
		p["current"] = 0
		cradle.profile = p
	else:
		cradle.profile = {}
	research.reload()
	return keep


static func restore(keep: Dictionary, gs: Variant, cradle: Variant, research: Variant) -> void:
	gs.flags = keep["flags"]
	gs.world = keep["world"]
	gs.upgrades = keep["upgrades"]
	gs.currencies = keep["currencies"]
	gs.stats = keep["stats"]
	gs._income_log = keep["income"]
	gs._crew_sales = keep["sales"]
	cradle.profile = keep["profile"]
	research.reload()


## A seeded random context over the real id sets (levels within 0..max).
static func random_ctx(rng: RandomNumberGenerator) -> Dictionary:
	var lv: Dictionary = {}
	for u: Dictionary in upgrades():
		if rng.randf() < 0.6:
			lv[str(u["id"])] = rng.randi_range(0, int(u.get("max_level", 5)))
	var done: Array = []
	var rs: Dictionary = raw("res://data/research.json")
	for n: Dictionary in rs.get("nodes", []):
		if rng.randf() < 0.5:
			done.append(str(n["id"]))
	var cr: Dictionary = raw("res://data/cradle.json")
	var hl: Dictionary = {}
	for h: Dictionary in cr.get("heirlooms", []):
		hl[str(h["id"])] = rng.randi_range(0, int(h.get("max", 5)))
	var mods: Array = []
	for m: Dictionary in cr.get("modifiers", []):
		if rng.randf() < 0.3:
			mods.append(str(m["id"]))
	var designs: Array = raw("res://data/designs.json").get("designs", [])
	return {"levels": lv, "research": done, "heirlooms": hl, "mods": mods,
		"design": str(designs[rng.randi_range(0, designs.size() - 1)]["id"]), "pet": rng.randi_range(-1, 10),
		"looks_only": rng.randf() < 0.2, "charm": rng.randf_range(0.0, 40.0), "nursery": rng.randi_range(0, 8),
		"profile": rng.randf() < 0.85}


## Every stat id that has a base value, a source or a consumer.
static func all_stats(cons: Dictionary = {}) -> Array[String]:
	var seen: Dictionary = {}
	for s: String in (raw("res://data/patch.json").get("stats", {}) as Dictionary):
		seen[s] = true
	for r: Dictionary in raw("res://data/robots.json").get("types", []):
		for s: String in (r.get("stats", {}) as Dictionary):
			seen["%s.%s" % [r["id"], s]] = true
	for e: Dictionary in sources():
		if not str(e["stat"]).begins_with("*"):
			seen[str(e["stat"])] = true
	for s: String in cons:
		if not s.begins_with("*"):
			seen[s] = true
	var out: Array[String] = []
	for s: String in seen:
		out.append(s)
	out.sort()
	return out

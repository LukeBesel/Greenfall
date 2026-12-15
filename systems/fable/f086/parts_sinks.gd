extends RefCounted
## [F086] Every Parts price a Verdance player meets around the Bot Fabricator, the Bellford
## bridge and the first rocket, read from the game's own data tables, and the recovery sum:
## how many first-cleaned hexes win a step back from an empty pocket.
## Read-only. Nothing here is wired into the game.

## The steps the planet's progress needs, in the order the game asks for them.
const CHAIN: Array[String] = ["bridge", "workshop", "fabricator", "depot", "rocket", "rocket_mk2"]
## Late, research-gated or other-planet prices are not Verdance's early sinks.
const SKIP_KEYS: Array[String] = ["_doc", "reserve", "grants", "reward", "gift", "arrival"]


static func _read(file: String) -> Dictionary:
	return Economy.read_json("res://data/%s.json" % file)


static func _walk(node: Variant, path: String, out: Array[Dictionary]) -> void:
	if node is Dictionary:
		var d: Dictionary = node
		if d.has("requires_research"):
			return
		for k: String in d:
			if k in SKIP_KEYS:
				continue
			var v: Variant = d[k]
			if v is Dictionary and k in ["cost", "repair_cost", "unlock"] and (v as Dictionary).get("parts") is float:
				out.append({"where": path, "parts": float(v["parts"])})
			else:
				_walk(v, path + "." + k if not (v is Dictionary and k == "unlock") else path, out)
	elif node is Array:
		var a: Array = node
		for i: int in a.size():
			var tag := str(a[i].get("id", a[i].get("name", i))) if a[i] is Dictionary else str(i)
			_walk(a[i], "%s[%s]" % [path, tag], out)


## The steps of CHAIN with their Parts price.
static func chain() -> Array[Dictionary]:
	var hub: Dictionary = _read("hub")
	var level := {}
	for lv: Dictionary in hub.get("levels", []):
		level[int(lv.get("level", 0))] = float((lv.get("cost", {}) as Dictionary).get("parts", 0.0))
	var mk2 := 0.0
	for t: Dictionary in _read("rockets").get("tiers", []):
		if int(t.get("tier", 0)) == 2:
			mk2 = float((t.get("cost", {}) as Dictionary).get("parts", 0.0))
	var price := {
		"bridge": float(_read("bellford")["bridge"]["cost"]["parts"]),
		"workshop": float(level.get(2, 0.0)),
		"fabricator": float(_read("fabricator")["verdance"]["cost"]["parts"]),
		"depot": float(level.get(3, 0.0)),
		"rocket": float(_read("camp")["builds"]["shuttle"]["cost"]["parts"]),
		"rocket_mk2": mk2}
	var out: Array[Dictionary] = []
	for id: String in CHAIN:
		out.append({"id": id, "parts": Currencies.price_units(float(price[id]))})
	return out


## Every other Parts price in Verdance's tables (optional machines, upgrades, looks, robots).
static func optional() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for file: String in ["camp", "glim", "workbench", "stations", "trash_bin", "telescope", "signal_tower", "style_parts", "ship_style"]:
		_walk(_read(file), file, out)
	var fab: Array[Dictionary] = []
	_walk(_read("fabricator")["verdance"].get("upgrades", []), "fabricator.upgrades", fab)
	out.append_array(fab)
	for lv: Dictionary in _read("hub").get("levels", []):
		if int(lv.get("level", 0)) >= 4 and (lv.get("cost", {}) as Dictionary).has("parts"):
			out.append({"where": "hub.level %d" % int(lv["level"]), "parts": float(lv["cost"]["parts"])})
	# The home base's outposts: each repair costs more than the last, then two levels each.
	var op: Dictionary = _read("outposts")
	var n: int = int((op.get("count", [4]) as Array).max())
	for i: int in n:
		out.append({"where": "outposts.repair %d" % (i + 1), "parts": float(op["repair_cost"]["parts"]) * pow(float(op.get("repair_growth", 1.0)), i)})
		for lv: Dictionary in op.get("levels", []):
			if (lv.get("cost", {}) as Dictionary).has("parts"):
				out.append({"where": "outposts.%d level %d" % [i + 1, int(lv["level"])], "parts": float(lv["cost"]["parts"])})
	# A full home crew at the Depot's size, cheapest type each time.
	var growth := float(Economy.robot_cfg.get("parts_growth", 1.2))
	var made := {"scoopie": 0, "haulbug": 0}
	for i: int in Fleet.crew_cap_at(3):
		var pick := "scoopie"
		for id: String in made:
			if float(Economy.robots[id].get("parts", 0)) * pow(growth, made[id]) < float(Economy.robots[pick].get("parts", 0)) * pow(growth, made[pick]):
				pick = id
		out.append({"where": "robots.%s %d" % [pick, int(made[pick]) + 1], "parts": float(Economy.robots[pick].get("parts", 0)) * pow(growth, made[pick])})
		made[pick] = int(made[pick]) + 1
	for row: Dictionary in out:
		row["parts"] = Currencies.price_units(float(row["parts"]))
	# The camp's rocket is in the chain, not here.
	return out.filter(func(r: Dictionary) -> bool: return not str(r["where"]).begins_with("camp.builds.shuttle"))


static func total(rows: Array[Dictionary]) -> float:
	var t := 0.0
	for r: Dictionary in rows:
		t += float(r["parts"])
	return t


## First-cleaned hexes that pay `parts` from an empty pocket: by salvage alone (a crew, or a
## player who never digs), and with the buried parts of those hexes dug too.
static func hexes_to_recover(parts: float, buried_per_hex: float = 0.0) -> int:
	return int(ceil(parts / (HexSalvage.per_hex() + buried_per_hex)))

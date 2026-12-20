extends RefCounted
## [C296] Archive continuity harness (Claude 2). Read-only over production data and helpers:
## maps every clue the player can read to the physical collectible it points at and to the
## archive key a pickup writes (flags.codex key, flags.treasures id, flags.songs.found id,
## Homeward relic, egg flag). Each row: {family, id, clue, place, planet, site, source, key, ok, why}.
## source: the production spawner/writer that makes the thing exist or unlock.
## No world is booted; positions are checked by the planners' inputs (site ids, hub plans,
## lane distances), not by physics. Reused by C297-C300 (archive key ledger + snapshot helpers).

const ORDINALS := {"first": 0, "second": 1, "third": 2}
const LANDMARK_SOURCE := "planet/orbit/sphere_field.gd landmark_defs = Economy.landmarks_for(\"\")"


## Codex keys with a production writer, by category. A category name maps to "dynamic" when its
## writer builds the key from live ids (junk/plants/robots/shards/animals/relics), otherwise to the
## literal keys found in production sources.
static func codex_writer_kind(key: String) -> String:
	var cat := key.get_slice(":", 0)
	var id := key.get_slice(":", 1)
	match cat:
		"junk":
			return "Codex.scan junk_removed" if id in Economy.junk_ids else ""
		"plants":
			return "Codex.scan garden"
		"robots":
			return "Codex.scan tier_/fleet" if id in Economy.robot_order else ""
		"shards":
			return "Codex.scan shards_found"
		"animals":
			return "fauna/fauna.gd sighting"
		"relics":
			return "systems/field_relics.gd reward"
		"landmarks":
			var where: Array[String] = globe_landmark_planets(id)
			if where.is_empty():
				return ""
			return "Codex.scan landmark within %.0f m on %s" % [Codex.LANDMARK_RANGE, ",".join(where)]
		"sightings":
			return "ui/telescope_view.gd" if id == "first_light" else ""
		"homeward":
			if id in ["charter", "buried_worlds"]:
				return "story/cradle_answers.gd"
			if id == "binary_suns":
				return "ui/system_map.gd"
			if id == "homecoming":
				return "story/homecoming.gd"
			if (Homeward.cfg().get("docs", {}) as Dictionary).has(id):
				return "homeward_director.gd beat record (event, not a pickup)"
			return ""
		"frontiers":
			return ""  # no production caller of Codex.unlock("frontiers:..") on 6762a034 (see C296 report)
	return ""


## The landmark ids a planet's globe can roll: SphereField._init sets Economy.landmarks_for("")
## and OrbitPlanet._planet_junk replaces it with the planet's registered junk biome set landmarks
## (PlanetLook.register_junk). Mirrors register_junk without the env's globe_junk mesh hook.
static func globe_landmarks(pid: String) -> Array[String]:
	var defs: Array = Economy.landmarks_for("")
	var bid := str(PlanetLook.junk(pid).get("biome", ""))
	if bid != "":
		var bs: Dictionary = Economy.biome_set(bid)
		if bs.is_empty():
			var src: Variant = PlanetLook.junk(pid).get("set", {})
			var path := str((src as Dictionary).get("path", "")) if src is Dictionary else ""
			if path != "" and FileAccess.file_exists(path):
				var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
				var key := str((src as Dictionary).get("key", ""))
				if v is Dictionary and key != "":
					v = (v as Dictionary).get(key, {})
				if v is Dictionary:
					bs = v
		if bs.has("landmarks"):
			defs = bs["landmarks"]
	var out: Array[String] = []
	for d: Dictionary in defs:
		out.append(str(d["id"]))
	return out


static func globe_landmark_planets(id: String) -> Array[String]:
	var out: Array[String] = []
	for pid: String in Treasures.planets():
		if id in globe_landmarks(pid):
			out.append(pid)
	return out


## Grep production code for a literal Codex key writer (used to prove the "frontiers" gap is real).
static func literal_writers(needle: String) -> Array[String]:
	var out: Array[String] = []
	for dir: String in ["res://systems", "res://story", "res://planet", "res://ui", "res://fauna", "res://scenes", "res://automation", "res://robots", "res://audio", "res://autoload", "res://core"]:
		_grep(dir, needle, out)
	return out


static func _grep(dir: String, needle: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			var p := dir.path_join(f)
			var src := FileAccess.get_file_as_string(p)
			if src.contains(needle):
				out.append(p)
	for sub: String in d.get_directories():
		_grep(dir.path_join(sub), needle, out)


static func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(treasure_rows())
	out.append_array(cd_rows())
	out.append_array(relic_rows())
	out.append_array(codex_rows())
	out.append_array(museum_rows())
	return out


## Treasures: hint names the base (by HubPlan name on Verdance, by ordinal elsewhere).
static func treasure_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pid: String in Treasures.planets():
		var order: Array = []
		for e: Dictionary in HubPlan.entries(pid):
			order.append(int(e["site"]))
		for d: Dictionary in Treasures.list(pid):
			var site := int(d["site"])
			var hint := str(d["hint"])
			var name := HubPlan.hub_name(pid, site)
			var ok := site in order
			var why := "" if ok else "site %d has no hub plan entry" % site
			var named := ""
			if ok and hint.contains(name):
				named = name
			else:
				for w: String in ORDINALS:
					if hint.contains(w + " base"):
						named = w
						if order.find(site) != int(ORDINALS[w]):
							ok = false
							why = "hint says %s base, site %d is order %d" % [w, site, order.find(site) + 1]
			if named == "":
				ok = false
				why = "hint names no base of site %d (%s)" % [site, name]
			out.append({"family": "treasure", "id": str(d["id"]), "clue": hint, "place": named, "planet": pid, "site": site,
				"source": "story/treasures.gd _plan/_spawn (reveal %s)" % d.get("reveal", "open"), "key": "flags.treasures:" + str(d["id"]), "ok": ok, "why": why})
	return out


## Every CD song with a file: where its intact copy physically comes from, and the clue texts.
static func cd_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var first := str(Tunes.first_cd_cfg().get("song", ""))
	var bonus := str(Tunes.first_cd_cfg().get("bonus_track", ""))
	for s: Dictionary in Tunes.songs():
		var id := str(s["id"])
		if not Tunes.has_file(id):
			continue
		var pid := Tunes.found_on(id)
		var row := {"family": "cd", "id": id, "planet": pid, "site": -1, "key": "flags.songs.found:" + id, "ok": true, "why": "",
			"clue": "Find the intact CD on %s to keep it." % Tunes.planet_name(Tunes.where_found(id)), "place": Tunes.where_found(id)}
		if Tunes.is_start(id):
			row.source = "owned from start"
			row.clue = ""
		elif id == first:
			row.source = "first CD by the Verdance start pad (Tunes.find_first_cd)"
			row.planet = str(Tunes.first_cd_cfg().get("planet", pid))
		elif id == bonus:
			row.source = "bonus track of the first CD (Tunes._first_disc_bonus)"
		elif Tunes.is_secret(id):
			row.source = "secret flag %s (Tunes.collect_secret_cds)" % s["secret"]
			row.clue = Tunes.secret_hint(id)
		elif Treasures.cd_hidden(pid, id):
			row.site = Treasures.cd_site(pid, id)
			row.source = "story/treasures.gd hidden CD at site %d" % row.site
			if pid == "verdance":
				row.clue = "USB clue! Find “%s” at %s." % [Tunes.title(id), HubPlan.hub_name(pid, row.site)]
		else:
			row.source = "planet/cd_finds.gd rubble roll on %s" % pid
		if pid not in Treasures.planets():
			row.ok = false
			row.why = "found_on %s is no planet" % pid
		out.append(row)
	return out


## Night ferry relics: hint distance and road side against the placer's DISTANCES / OFFSETS.
static func relic_rows() -> Array[Dictionary]:
	var FR := preload("res://systems/field_relics.gd")
	var out: Array[Dictionary] = []
	var defs: Array[Dictionary] = FR.catalog()
	for i: int in defs.size():
		var d: Dictionary = defs[i]
		var m := int(FR.DISTANCES[i])
		var ok := str(d.hint).contains("%d m" % m)
		var why := "" if ok else "hint distance is not %d m" % m
		# The previous relic's note points here: distance and side of the road.
		if i > 0:
			var prev := str(defs[i - 1].desc)
			if not prev.contains("%d m" % m):
				ok = false
				why += " prev note lacks %d m" % m
			var same_side := signf(FR.OFFSETS[i]) == signf(FR.OFFSETS[i - 1])
			var says_other := prev.contains("other side") or prev.contains("across the road")
			var says_back := prev.contains("back on")
			if i == 1 and not str(d.hint).contains("other side") and not same_side:
				ok = false
				why += " hint hides the side change"
			if says_other and same_side or says_back and signf(FR.OFFSETS[i]) != signf(FR.OFFSETS[0]):
				ok = false
				why += " side wording vs OFFSETS"
		out.append({"family": "relic", "id": str(d.id), "clue": str(d.hint), "place": "%d m, offset %+.0f m" % [m, FR.OFFSETS[i]],
			"planet": "verdance", "site": 0, "source": "systems/field_relics.gd _plan lane", "key": "flags.codex:relics:" + str(d.id), "ok": ok, "why": why.strip_edges()})
	return out


static func codex_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in Codex.entries():
		var key := str(e["key"])
		var src := codex_writer_kind(key)
		out.append({"family": "codex", "id": key, "clue": str(e["hint"]), "place": "", "planet": "", "site": -1,
			"source": src, "key": "flags.codex:" + key, "ok": src != "", "why": "" if src != "" else "no production writer reaches this key"})
	return out


static func museum_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for x: Dictionary in Museum.cfg().get("exhibits", []):
		var kind := str(x.get("kind", ""))
		var ref := str(x.get("ref", ""))
		var src := ""
		match kind:
			"treasure":
				src = "story/treasures.gd"
			"egg", "egg_parts":
				src = "story/eggs.gd (placement: see O091)" if not Codex.egg_defs().filter(func(e: Dictionary) -> bool: return str(e["id"]) == ref).is_empty() else ""
			"eggs":
				src = "story/eggs.gd all curiosities"
			"shards":
				src = "ShardSystem"
			"trinkets":
				src = "systems/collection.gd"
			"relic":
				for k: int in Homeward.planets().size():
					if str(Homeward.planet_def(k).get("relic", "")) == ref:
						src = "Homeward restore planet %d" % k
		out.append({"family": "museum", "id": str(x["id"]), "clue": Museum.hint(x), "place": "", "planet": str(x.get("planet", "")), "site": -1,
			"source": src, "key": "museum:" + kind + ":" + ref, "ok": src != "" and Museum.hint(x) != "", "why": "" if src != "" else "no source"})
	return out


static func as_text(rs: Array[Dictionary]) -> String:
	var lines: PackedStringArray = []
	for r: Dictionary in rs:
		lines.append("%s|%s|%s|%s|site %d|%s|%s|%s" % [r.family, r.id, "OK" if r.ok else "GAP", r.planet, r.site, r.source, r.key, r.why])
	return "\n".join(lines)

class_name Codex
extends RefCounted
## Codex entries (data/codex.json), listed and unlocked as Lumi finds them.
## Unlocked keys ("junk:metal") persist in GameState.flags["codex"] (an Array).

const PATH: String = "res://data/codex.json"
const Discoveries := preload("res://systems/codex_discoveries.gd")
## Landmarks count as found when Patch is this close (m).
const LANDMARK_RANGE: float = 7.0

static var _cfg: Dictionary = {}
static var _entries: Array[Dictionary] = []
static var _entries_locale: String = ""  # the language _entries was read in


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


## The categories the Codex lists. [one planet] Without the ones this release cannot fill
## (OnePlanet.codex_hidden: data/homeward.json closed.hide_codex).
static func categories() -> Array:
	var all: Array = cfg().get("categories", [])
	if not OnePlanet.on():
		return all
	return all.filter(func(c: Dictionary) -> bool: return not OnePlanet.codex_hidden(str(c["id"])))


## [one planet] The entries the Codex lists, in display order: entries() without the hidden ones.
## entries() itself stays whole, so a save that holds a hidden entry still loads and unlocks.
static func shown() -> Array[Dictionary]:
	if not OnePlanet.on():
		return entries()
	var empty := _empty_categories()
	var out: Array[Dictionary] = []
	for e: Dictionary in entries():
		if e["cat"] not in empty and not OnePlanet.codex_hidden(str(e["key"])):
			out.append(e)
	return out


## All entries in display order: {key, cat, id, name, desc, hint}.
static func entries() -> Array[Dictionary]:
	# The names and texts are translated as they are read, so a language change reads them again
	# (German stayed on the pages after a switch to Japanese or back to English).
	var locale: String = TranslationServer.get_locale()
	if not _entries.is_empty() and _entries_locale == locale:
		return _entries
	_entries.clear()
	_entries_locale = locale
	var c: Dictionary = cfg()
	for id: String in Economy.junk_ids:
		var e: Dictionary = c.get("junk", {}).get(id, {})
		_add("junk", id, TranslationServer.translate(str(Economy.junk_types[id].get("name", id))), e)
	var plants: Array = Economy.read_json("res://data/plants.json").get("species", [])
	for sp: Dictionary in plants:
		var e: Dictionary = c.get("plants", {}).get(str(sp["id"]), {})
		_add("plants", str(sp["id"]), TranslationServer.translate(str(e.get("name", str(sp["id"]).capitalize()))), e)
	for id: String in Economy.robot_order:
		_add("robots", id, TranslationServer.translate(str(Economy.robots[id].get("name", id))), c.get("robots", {}).get(id, {}))
	for s: Dictionary in Economy.read_json("res://data/shards.json").get("shards", []):
		var e: Dictionary = (c.get("shards", {}).get(str(s["id"]), {}) as Dictionary).duplicate()
		e["hint"] = TranslationServer.translate("Somewhere under the trash.")
		e["desc"] = TranslationServer.translate(str(e.get("desc", ""))) + "\n\n" + TranslationServer.translate(str(s.get("body", "")))
		_add("shards", str(s["id"]), TranslationServer.translate(str(s.get("title", s["id"]))), e)
	var seen: Dictionary = {}
	var lms: Array = Economy.landmarks.duplicate()
	for b: Variant in Economy.biome_sets.values():
		lms.append_array((b as Dictionary).get("landmarks", []))
	for l: Dictionary in lms:
		var lid: String = str(l["id"])
		if seen.has(lid):
			continue
		seen[lid] = true
		var e: Dictionary = c.get("landmarks", {}).get(lid, {})
		_add("landmarks", lid, TranslationServer.translate(str(e.get("name", lid.capitalize()))), e)
	# [biomes] Frontier districts and their mechanics (unlocked by planet/frontier_district.gd).
	var fr: Dictionary = c.get("frontiers", {})
	for fid: String in fr:
		_add("frontiers", fid, TranslationServer.translate(str(fr[fid].get("name", fid.capitalize()))), fr[fid])
	# [home] Homeward: the system campaign (unlocked by story/cradle_answers.gd, systems/homeward_director.gd).
	var hw: Dictionary = c.get("homeward", {})
	for hid: String in hw:
		_add("homeward", hid, TranslationServer.translate(str(hw[hid].get("name", hid.capitalize()))), hw[hid])
	var hdocs: Dictionary = Homeward.cfg().get("docs", {})  # the planet memos and intercepts, read again here
	for dk: String in hdocs:
		var de: Dictionary = {"desc": hdocs[dk].get("body", ""), "hint": TranslationServer.translate("Found on the planet it belongs to.")}
		_add("homeward", dk, TranslationServer.translate(str(hdocs[dk].get("title", dk))), de)
	# [wild] Animals (unlocked on first sighting by fauna/fauna.gd).
	var an: Dictionary = c.get("animals", {})
	for aid: String in an:
		_add("animals", aid, TranslationServer.translate(str(an[aid].get("name", aid.capitalize()))), an[aid])
	for d: Dictionary in FaunaRules.defs():  # a planet's own animals bring their page with them
		if d.has("codex"):
			_add("animals", str(d["id"]), TranslationServer.translate(str(d["name"])), d["codex"])
	# [scope] Seen through the Telescope (ui/telescope_view.gd).
	var si: Dictionary = c.get("sightings", {})
	for sid: String in si:
		_add("sightings", sid, TranslationServer.translate(str(si[sid].get("name", sid.capitalize()))), si[sid])
	for relic: Dictionary in preload("res://systems/field_relics.gd").catalog():
		_add("relics", relic.id, relic.name, relic)
	var activities: Dictionary = c.get("activities", {})
	for id: String in activities:
		_add("activities", id, TranslationServer.translate(str(activities[id].get("name", id))), activities[id])
	return _entries


static func _add(cat: String, id: String, name: String, e: Dictionary) -> void:
	_entries.append({"key": "%s:%s" % [cat, id], "cat": cat, "id": id, "name": name,
		"desc": TranslationServer.translate(str(e.get("desc", ""))), "hint": TranslationServer.translate(str(e.get("hint", "Not found yet.")))})


static func entry(key: String) -> Dictionary:
	for e: Dictionary in entries():
		if e["key"] == key:
			return e
	return {}


static func unlocked_list() -> Array:
	var v: Variant = GameState.flags.get("codex")
	if not (v is Array):
		v = []
		GameState.flags["codex"] = v
	return v


static func is_unlocked(key: String) -> bool:
	var v: Variant = GameState.flags.get("codex")
	return v is Array and key in (v as Array)


## Returns true when newly unlocked.
static func unlock(key: String) -> bool:
	if is_unlocked(key) or entry(key).is_empty():
		return false
	unlocked_list().append(key)
	EventBus.codex_unlocked.emit(key)
	return true


## Keep one real, visible find until the player opens the book. Never point
## at scenery or weather, or an entry hidden by the current campaign.
static func introduce(found: Array[String]) -> String:
	if GameState.flags.has("codex_lesson"):
		return ""
	for key: String in found:
		if key.begins_with("landmarks:") or key.begins_with("activities:") or not is_unlocked(key) or OnePlanet.codex_hidden(key):
			continue
		var item := entry(key)
		if item.is_empty():
			continue
		GameState.flags["codex_lesson"] = key
		return lesson_text(item)
	return ""


static func lesson_text(item: Dictionary) -> String:
	if item.is_empty():
		return ""
	var control := Settings.glyph("open_juno")
	return TranslationServer.translate("You found %s! The Codex keeps your discoveries. Open it with %s.") % [TranslationServer.translate(item["name"]), control]


## Entries found, of the ones listed ([one planet] a hidden one an old save holds is not counted).
static func count(cat: String = "*") -> int:
	var n: int = 0
	for k: Variant in unlocked_list():
		if (cat == "*" or str(k).begins_with(cat + ":")) and not OnePlanet.codex_hidden(str(k)):
			n += 1
	return n


## A section marked "hide" joins the list and its totals on the first find.
static func _empty_categories() -> Array:
	return categories().filter(func(c: Dictionary) -> bool: return bool(c.get("hide", false)) and count(str(c["id"])) == 0) \
		.map(func(c: Dictionary) -> String: return str(c["id"]))


static func total(cat: String = "*") -> int:
	var out: Array = [] if OnePlanet.on() else _empty_categories()
	var n: int = 0
	for e: Dictionary in shown():
		if (cat == "*" or e["cat"] == cat) and not e["cat"] in out:
			n += 1
	return n


## Kilograms per compartment unit of a junk type.
static func kg_per_unit(type_id: String) -> float:
	return float(cfg().get("junk", {}).get(type_id, {}).get("kg_per_unit", 1.0))


## Lifetime kg of junk removed (type "*" = all types).
static func junk_kg(type_id: String = "*") -> float:
	return kg_of(GameState.stats.get("junk_removed", {}), type_id)


## The same for one world's stats.junk_removed (junk type -> units).
static func kg_of(d: Dictionary, type_id: String = "*") -> float:
	var kg: float = 0.0
	for t: String in d:
		if type_id == "*" or t == type_id:
			kg += float(d[t]) * kg_per_unit(t)
	return kg


## Unlocks everything the current game state shows was found. Returns new keys.
## `world` (the slice) is optional: with it, plants in the ground, robots in the fleet and
## nearby landmarks are checked too.
static func scan(world: Node = null) -> Array[String]:
	var out: Array[String] = []
	var jr: Dictionary = GameState.stats.get("junk_removed", {})
	for t: String in jr:
		if float(jr[t]) > 0.0 and unlock("junk:" + t):
			out.append("junk:" + t)
	for s: Variant in GameState.flags.get("shards_found", []):
		if unlock("shards:" + str(s)):
			out.append("shards:" + str(s))
	for id: String in Economy.robot_order:
		if GameState.flags.has("tier_" + id) and unlock("robots:" + id):
			out.append("robots:" + id)
	if Homeward.answered():  # a quit right after the answer, or a save older than these pages (story/cradle_answers.gd)
		unlock("homeward:charter")
		unlock("homeward:buried_worlds")
	for id: String in cfg().get("activities", {}):
		var key := "activities:" + id
		if not is_unlocked(key) and Discoveries.seen(id, world) and unlock(key):
			out.append(key)
	if world == null:
		return out
	var fleet: Variant = world.get("fleet")
	if fleet is Fleet:
		for id: String in Economy.robot_order:  # count(): the globe's robots are records, not nodes
			if not is_unlocked("robots:" + id) and (fleet as Fleet).count(id) > 0 and unlock("robots:" + id):
				out.append("robots:" + id)
	var garden: Variant = world.get("garden")
	if garden is Garden:
		var g: Garden = garden
		# Once a second: only for plants not in the Codex yet, and never plant by plant in script (a
		# finished planet has over 400,000). In the order they came up, as before.
		var firsts: Array[int] = []
		for si: int in g.species.size():
			if not is_unlocked("plants:" + str(g.species[si]["id"])):
				var at: int = g.slot_species.find(si)
				if at >= 0:
					firsts.append(at)
		firsts.sort()
		for at: int in firsts:
			var key: String = "plants:" + str(g.species[g.slot_species[at]]["id"])
			if unlock(key):
				out.append(key)
	var patch: Variant = world.get("patch")
	var field: Variant = world.get("field")
	if patch is Node3D and field is HexField:
		var p: Vector3 = (patch as Node3D).global_position
		for l: Dictionary in (field as HexField).landmarks:
			var key: String = "landmarks:" + str(l["model"])
			if is_unlocked(key):
				continue
			var lp: Variant = l.get("pos")
			var near: bool = lp is Vector3 and OrbitUp.ground_dist(p, lp as Vector3) < LANDMARK_RANGE  # [orbB] along the ground
			# A stove or a barrel goes with the trash of its hex, for good: it counts as seen then.
			if (near or _went_with_trash(field, l)) and unlock(key):
				out.append(key)
		if _all_clean(world):  # crews can finish a planet far from Lumi: nothing of it is left to see
			for d: Dictionary in field.get("landmark_defs"):
				if Economy.landmark_is_junk(str(d["id"])) and unlock("landmarks:" + str(d["id"])):
					out.append("landmarks:" + str(d["id"]))
	return out


static func _went_with_trash(field: HexField, l: Dictionary) -> bool:
	return bool(l.get("junk", false)) and bool(l.get("gone", false)) and field.is_clean(int(l["hex"]))


## Every base's land on this planet is clean.
static func _all_clean(world: Node) -> bool:
	var so: SliceOrbit = world.get("orbit") as SliceOrbit
	var sm: SiteManager = so.globe.site_manager if so and so.globe else null
	if sm == null or not sm.all_regions_count():
		return false
	var c: Vector2i = sm.live_counts()
	return c.y > 0 and c.x >= c.y


# --- Curiosities (easter eggs, data/eggs.json) ------------------------------------------

static var _eggs: Array = []


static func egg_defs() -> Array:
	if _eggs.is_empty():
		_eggs = Economy.read_json("res://data/eggs.json").get("eggs", [])
	return _eggs


## Where an egg can turn up, for the Curiosities page.
static func egg_where(e: Dictionary) -> String:
	if bool(e.get("starter", false)):
		return TranslationServer.translate("Old Town")
	if str(e.get("where", "")) == "wild":
		var b: String = str(e.get("biome", ""))
		var bs: Dictionary = Economy.biome_set(b)
		return TranslationServer.translate("Wilderness bases") + (TranslationServer.translate(" · often %s") % TranslationServer.translate(str(bs.get("name", b.capitalize()))) if b != "" else "")
	if str(e.get("where", "")) == "frontier":  # [late]
		var fb: String = str(e.get("biome", ""))
		var loc: Dictionary = EggPropsLate.frontier_sites().get(fb, {})
		if not GameState.orbit.is_empty() and not loc.is_empty():
			var pid := str(loc["planet"])
			var k := Homeward.planet_index(pid)
			if k > 0 and not Homeward.discovered(k) and not kept_curiosity(str(e["id"])):
				return TranslationServer.translate("Frontiers") + " · ? ? ?"
			return TranslationServer.translate("Frontiers") + " · " + Homeward.planet_name(k) + " · " + HubPlan.hub_name(pid, int(loc["site"]))
		return TranslationServer.translate("Frontiers") + TranslationServer.translate(" · %s") % TranslationServer.translate(str(Economy.biome_set(fb).get("name", fb.capitalize().replace("_", " "))))
	if str(e.get("where", "")) == "new_world":  # [late]
		return TranslationServer.translate("Other worlds")
	return TranslationServer.translate("Anywhere")


## Every curiosity in data order: {id, name, found, hint, lore, toast, where, reward, parts, parts_seen}.
## Unfound entries keep their name and lore too; the page decides what to show.
static func curiosities() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in egg_defs():
		if egg_hidden(e):
			continue
		var id: String = str(e["id"])
		var bits: Array[String] = []
		var rew: Dictionary = e.get("reward", {})
		for k: String in rew:
			bits.append(L10nFmt.reward(k, int(rew[k])))  # [i18n2]
		var parts: int = int(e.get("parts", 1))
		out.append({
			"id": id, "name": TranslationServer.translate(str(e.get("name", id))), "found": kept_curiosity(id),
			"hint": TranslationServer.translate(str(e.get("hint", "Keep exploring."))), "lore": TranslationServer.translate(str(e.get("lore", ""))), "toast": TranslationServer.translate(str(e.get("toast", ""))),
			"where": egg_where(e), "reward": "  ".join(bits), "parts": parts,
			"parts_seen": kept_parts(id).size() if parts > 1 else 0,
		})
	return out


## [one planet] A curiosity that lies on a planet this release has not opened (data/eggs.json
## "where", data/homeward.json closed.hide_egg_where). Left out of the page and its counts.
static func egg_hidden(e: Dictionary) -> bool:
	if OnePlanet.on() and not GameState.orbit.is_empty() and e.get("where") == "frontier":
		var loc: Dictionary = EggPropsLate.frontier_sites().get(str(e.get("biome", "")), {})
		return OnePlanet.planet_closed(str(loc.get("planet", "")))
	return OnePlanet.hidden("hide_egg_where", str(e.get("where", "")))


static func kept_parts(id: String) -> Array:
	var parts := EggCollect.parts(id)
	if id == "gnomes":
		for part: Variant in GameState.flags.get("museum_gnomes", []):
			if int(part) not in parts:
				parts.append(int(part))
	return parts


static func kept_curiosity(id: String) -> bool:
	return EasterEggs.is_found(id) or id in GameState.flags.get("museum_eggs", [])


static func curiosities_total() -> int:
	return egg_defs().filter(func(e: Dictionary) -> bool: return not egg_hidden(e)).size()


static func curiosities_found() -> int:
	var n: int = 0
	for e: Dictionary in egg_defs():
		if not egg_hidden(e) and kept_curiosity(str(e["id"])):
			n += 1
	return n

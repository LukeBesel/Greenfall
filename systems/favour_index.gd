class_name FavourIndex
extends RefCounted
## One fresh row per finished favour, in planet order. Site and id are local
## to that planet. Opening a book must never start a job or post a reward.
const VERDANCE := preload("res://planet/planets/verdance/favours/rules.gd")
const ANVIL := preload("res://planet/planets/anvil/fun/favour_rules.gd")
const OCHRE := "res://planet/planets/ochre/favours/favour_rules.gd"
const TIDEWELL := "res://planet/planets/tidewell/fun_favours.json"
const RIME := "res://planet/planets/rime/fun/favours.json"
const PLANETS := ["verdance", "ochre", "tidewell", "rime", "anvil"]


## Call once when opening a page, never from a frame loop. Use the live record
## here, including work since the last save. Only read other visited worlds
## in the same profile. A detached slot has no neighbours.
static func campaign() -> Array[Dictionary]:
	var here := PlanetCfg.current_or()
	var worlds: Variant = CradleMode.profile.get("worlds")
	if not worlds is Array or worlds.is_empty() or SaveManager.slot < 0:
		return on_planet(here, GameState.flags)
	if SaveManager.slot != int(CradleMode.current_world().get("slot", -1)):
		return on_planet(here, GameState.flags)
	var slots := {}
	for planet: String in PLANETS:
		var k := Homeward.planet_index(planet)
		if planet == here or k < 0 or not Homeward.planet_open(k):
			continue
		var i := Homeward.world_of(k)
		if i >= 0:
			slots[planet] = worlds[i].get("slot", -1)
	return _collect(here, GameState.flags, SaveManager.slot, slots, _head)


static func _head(slot: int) -> Dictionary:
	return SaveManager.read_world_head(SaveManager.slot_path(slot))


static func _collect(here: String, live: Dictionary, active: int, slots: Dictionary, read_head: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen := [active]
	for planet: String in PLANETS:
		if planet == here:
			out.append_array(on_planet(planet, live))
			continue
		var slot: Variant = slots.get(planet)
		if not (slot is int or slot is float) or not is_finite(float(slot)):
			continue
		if slot < 0 or slot != int(slot) or int(slot) in seen:
			continue
		seen.append(int(slot))
		var head := _book(read_head.call(int(slot)))
		out.append_array(on_planet(planet, _book(head.get("flags"))))
	return out


static func _book(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


static func _done(book: Dictionary, id: String) -> bool:
	var done: Variant = _book(book.get(id)).get("done")
	return done is bool and done


## Use the known jobs, never the number of keys in a save. The live helpers
## for several planets create empty records when a note is first examined.
static func on_planet(planet: String, flags: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if flags.is_empty():
		return out
	match planet:
		"verdance":
			var jobs: Dictionary = Economy.read_json(VERDANCE.DATA).get("favours", {})
			var book := _book(flags.get(VERDANCE.FLAG))
			for hub: Dictionary in HubPlan.entries(planet):
				var id := str(_book(jobs.get(hub.get("id"))).get("id", ""))
				if id != "" and _done(book, id):
					out.append({"planet": planet, "site": int(hub["site"]), "id": id})
		"ochre":
			# Ochre stores the work itself, without a done flag. Only its
			# rules can validate a rope or distinguish a full rack from a win.
			if ResourceLoader.exists(OCHRE):
				var rules: Variant = load(OCHRE)
				for site: int in rules.JOBS:
					var id := "ochre_favour_%d" % site
					if flags.has(id) and rules.done(site, rules.read(site, flags[id])):
						out.append({"planet": planet, "site": site, "id": id})
		"tidewell":
			var plays: Dictionary = Economy.read_json(TIDEWELL).get("plays", {})
			var notes := _book(_book(flags.get("tw_fun")).get("favours"))
			var book := _book(notes.get("favs"))
			for id: String in plays:
				if _done(book, id):
					out.append({"planet": planet, "site": int(plays[id]["site"]), "id": id})
		"rime":
			var sites: Dictionary = Economy.read_json(RIME).get("sites", {})
			var book := _book(flags.get("rime_fun_favours"))
			for id: String in sites:
				if _done(book, id):
					out.append({"planet": planet, "site": int(sites[id]), "id": id})
		"anvil":
			var book := _book(_book(flags.get("anvil_fun")).get("favours"))
			for site: int in ANVIL.SITES:
				if _done(book, str(site)):
					out.append({"planet": planet, "site": site, "id": str(site)})
	return out

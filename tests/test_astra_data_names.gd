extends GutTest
## Check references at their source. The game often falls back to a default when an id is
## misspelled. Use the catalogues themselves, before the fallback, and print the consuming key.

var _files: Dictionary = {}
var _planets: Array
var _sites: Dictionary = {}
var _research: Array
var _plants: Array
var _builds: Array
var _tech: Array


func _data(file: String) -> Dictionary:
	if not _files.has(file):
		_files[file] = Economy.read_json("res://data/" + file + ".json")
	return _files[file]


func _column(rows: Array, field: String = "id") -> Array:
	return rows.map(func(row: Dictionary) -> Variant: return row[field])


func before_all() -> void:
	_planets = _column(_data("homeward")["planets"])
	for p: String in _planets:
		_sites[p] = _column(HubPlan.entries(p), "site")
	_research = _column(_data("research")["nodes"] + _data("research")["story_unlocks"])
	_plants = _column(_data("plants")["species"])
	_builds = _column(_data("builds")["builds"])
	_tech = _column(_data("homeward")["tech"])


## A reference can be a single id, a list of ids, or a table keyed by id (e.g. robot counts).
func _check(at: String, value: Variant, known: Variant) -> void:
	if value is Array:
		for i: int in value.size():
			_check("%s[%d]" % [at, i], value[i], known)
	elif value is Dictionary:
		for key: String in value:
			if not key.begins_with("_"):
				_check(at + "." + key, key, known)
	else:
		assert_true(value in known, "%s references unknown id '%s'" % [at, value])


func _fields(at: String, row: Dictionary, tables: Dictionary) -> void:
	for field: String in tables:
		if row.has(field):
			_check(at + "." + field, row[field], tables[field])


func test_robot_recipes_locker_parts_and_rewards() -> void:
	var parts := _column(_data("parts")["types"])
	var robots: Dictionary = _data("robots")
	var roles := _column(robots["types"], "role")
	for bot: Dictionary in robots["types"]:
		var at := "robots.json.types[%s]" % bot["id"]
		_fields(at, bot, {"recipe": parts, "requires_research": _research, "planet": _planets})
		_check(at + ".upgrades.stat", _column(bot["upgrades"], "stat"), bot["stats"])
	_fields("robots.json.arrival_upgrades", robots["arrival_upgrades"], {"robots": Economy.robots, "levels": _planets})
	_check("robots.json.part_drop", robots["part_drop"], Economy.junk_types)
	var kit := _data("robot_parts")
	var slots := _column(kit["slots"])
	for part: Dictionary in kit["parts"]:
		var at := "robot_parts.json.parts[%s]" % part["id"]
		_fields(at, part, {"slot": slots, "roles": roles})
		# RobotBuilder.craft_parts treats an empty part as a flat price.
		_fields(at + ".source", part["source"], {"part": parts + [""], "research": _research})
	var rewards := {"builder": _column(kit["parts"]), "livery": _column(_data("events")["liveries"])}
	for reward: Dictionary in _data("events")["contracts"]["track"]:
		if rewards.has(reward["kind"]):
			_check("events.json.contracts.track[n=%d].id" % reward["n"], reward.get("id"), rewards[reward["kind"]])
	for item: Dictionary in _data("cradle")["heirlooms"]:
		_fields("cradle.json.heirlooms[%s].start" % item["id"], item.get("start", {}), {"robots": Economy.robots})
	var mixes := {"default_mix": Economy.robots, "unlock_planet": _planets, "unlock_bases": _planets}
	var fabricator := _data("fabricator")
	_fields("fabricator.json", fabricator, mixes)
	for planet: String in _planets:
		_fields("fabricator.json." + planet, fabricator.get(planet, {}), mixes)


func test_research_unlocks_and_workbench() -> void:
	var research := _data("research")
	var branches := _column(research["branches"])
	for section: String in ["nodes", "story_unlocks"]:
		for node: Dictionary in research[section]:
			var at := "research.json.%s[%s]" % [section, node["id"]]
			_fields(at, node, {"branch": branches, "requires": _research, "requires_tech": _tech})
			for condition: Array in node.get("any", []) + node.get("when", []):
				if condition[0] == "owned":
					_check(at + ".owned", condition[1], Economy.robots)
			for effect: Dictionary in node["effects"]:
				_fields(at + ".effects", effect, {"unlock_robot": Economy.robots, "unlock_plant": _plants})
				var stat: String = effect.get("stat", "")
				if stat.contains("."):
					var bot: Dictionary = Economy.robots.get(stat.get_slice(".", 0), {})
					_check(at + ".effects.stat " + stat, stat.substr(stat.find(".") + 1), bot.get("stats", {}))
				elif effect.has("stat"):
					_check(at + ".effects.stat", stat, Economy.patch_base.keys() + Research.STAT_NAMES.keys())
	var stations := _data("stations").keys()
	stations.erase("_doc")
	for upgrade: Dictionary in _data("upgrades")["upgrades"]:
		var at := "upgrades.json.upgrades[%s]" % upgrade["id"]
		_fields(at, upgrade, {"requires": Economy.upgrade_defs, "stat": Economy.patch_base,
			"requires_research": _research, "requires_station": stations})
		for level: Dictionary in upgrade.get("chart_levels", []):
			_check(at + ".chart_levels.planet", level["planet"], _planets)
	var bench := _data("workbench")
	_check("workbench.json.upgrade_order", bench["upgrade_order"], Economy.upgrade_defs)
	for tier: Dictionary in bench["tiers"]:
		_fields("workbench.json.tiers[%s]" % tier["name"], tier,
			{"build": _builds, "tabs": bench["tabs"], "grants_research": _research})
	var glim := _data("glim")
	for track: Dictionary in glim["tracks"]:
		_fields("glim.json.tracks[%s]" % track["id"], track, {"requires": _column(glim["tracks"])})
	for shell: Dictionary in glim["shells"]:
		_fields("glim.json.shells[%s]" % shell["id"], shell, {"pair": _column(_data("designs")["designs"])})
	_check("camp.json.builds", _data("camp")["builds"], _builds)
	_check("telescope.json.requires_research", _data("telescope")["requires_research"], _research)
	for frontier: Dictionary in _data("frontiers")["kinds"]:
		_fields("frontiers.json.kinds[%s].unlock" % frontier["id"], frontier["unlock"],
			{"research": _research, "frontier": _column(_data("frontiers")["kinds"])})


func test_icon_lookup_keys_belong_to_the_data_they_decorate() -> void:
	# Check the data keys that select pictures. The drawing code owns the icon names.
	_check("ui/objective_card.gd ROBOT_PICS", ObjectiveCard.ROBOT_PICS, Economy.robots)
	_check("ui/objective_card.gd UPGRADE_PICS", ObjectiveCard.UPGRADE_PICS, Economy.upgrade_defs)
	_check("ui/bench_lists.gd STEP_ICON", BenchLists.STEP_ICON, _builds)
	var roles := _column(_data("robots")["types"], "role")
	_check("ui/bench_bots.gd ROLE_ICON", BenchBots.ROLE_ICON, roles)
	_check("ui/robot_card.gd ROLE_ICON", RobotCard.ROLE_ICON, roles)


func test_robot_character_overrides_use_known_models_and_actions() -> void:
	var shared := _data("robot_character")
	var files := {"robot_character.json": shared}
	for p: String in _planets:
		files["planets/%s/robots_character.json" % p] = PlanetFiles.read(p, "robots_character.json")
	for file: String in files:
		var cfg: Dictionary = files[file]
		var acts: Dictionary = shared["acts"].duplicate()
		acts.merge(cfg.get("acts", {}))
		_fields(file, cfg, {"models": Economy.robots})
		for section: String in ["traits", "models"]:
			for key: String in cfg.get(section, {}):
				var at := "%s.%s.%s" % [file, section, key]
				var row: Dictionary = cfg[section][key]
				_fields(at, row, {"models": Economy.robots, "not_models": Economy.robots, "without": acts, "reply": acts})
				_check(at + ".habits.act", _column(row.get("habits", []), "act"), acts)


func test_planet_tables_and_late_works() -> void:
	_check("homeward.json.planets", _planets, PlanetCfg.ids())
	for file: String in ["fauna", "plants", "museum", "story_arc", "look_back", "solar_system", "crew_pace", "late_works"]:
		_check(file + ".json.planets", _data(file)["planets"], _planets)
	for file: String in ["life", "landmarks", "sound"]:
		_check(file + ".json.planets", _data(file)["planets"], PlanetCfg.ids(true))
	for tech: Dictionary in _data("homeward")["tech"]:
		_check("homeward.json.tech[%s].planet" % tech["id"], tech["planet"], _planets)
	for p: String in _data("late_works")["planets"]:
		for work: Dictionary in _data("late_works")["planets"][p]["works"]:
			var at := "late_works.json.planets.%s.works[%s]" % [p, work["id"]]
			_check(at + ".base", work["base"], _sites.get(p, []))
			assert_true(ResourceLoader.exists(work["model"]), at + ".model " + str(work["model"]))


func test_planet_routes_chapters_and_departures() -> void:
	var tables := {"robot": Economy.robots.keys() + ["any"], "tier": Economy.robots.keys() + ["any"],
		"upgrade": Economy.upgrade_defs, "research": _research, "build": _builds}
	for p: String in _planets:
		var dir := "planets/%s/" % p
		var route := PlanetSteps.own_chain(p)
		for section: String in ["objectives", "goals"]:
			var file := dir + "route.json" if route.has(section) else section + ".json"
			var rows: Array = route[section] if route.has(section) else _data(section)[section]
			for i: int in rows.size():
				var row: Dictionary = rows[i]
				var at := "%s.%s[%s]" % [file, section, row.get("id", i)]
				if tables.has(row.get("type")):
					_check(at + ".key", row.get("key"), tables[row["type"]])
				# Route markers use one-based main-path order, unlike the site numbers below.
				if section == "objectives" and row.has("hub"):
					var order: float = row["hub"]
					assert_true(order == floorf(order) and order >= 2 and order <= HubPlan.main_total(p),
						"%s.hub = %s" % [at, order])
		# Include hub_fly, hub_wake and rocket_tier steps generated by PlanetSteps.expand_own.
		var steps := Chapters.story_ids(p) + Chapters.goal_ids(p)
		var chapters := dir + "chapters.json" if PlanetFiles.path_of(p, "chapters.json") != "" else "chapters.json." + p
		for chapter: Dictionary in Chapters.list(p):
			_check("%s[%s].starts_at" % [chapters, chapter["id"]], chapter["starts_at"], steps)
		_fields(dir + "story.json", PlanetFiles.read(p, "story.json"), {"steps": steps, "juno": steps})
		var home := PlanetFiles.read(p, "homeward.json")
		_fields(dir + "homeward.json.leave", home.get("leave", {}), {"story": steps})
		_fields(dir + "homeward.json.arrival", home.get("arrival", {}),
			{"robots": Economy.robots, "robot_tier": Economy.robots})
		_fields(dir + "homeward.json", home, {"mods": _column(_data("cradle")["modifiers"]),
			"type": _column(_data("cradle")["world_types"]), "relic": _data("homeward")["relics"]})
		for need: Array in home.get("needs_tech", []):
			_check(dir + "homeward.json.needs_tech", need[0], _tech)


func test_planet_bases_and_local_finds() -> void:
	var frontier: Dictionary = _data("eggs")["frontier_sites"]
	for biome: String in frontier:
		var loc: Dictionary = frontier[biome]
		var spot := "eggs.json.frontier_sites." + biome
		_check(spot + ".planet", loc.get("planet"), _planets)
		_check(spot + ".site", loc.get("site"), _sites.get(loc.get("planet", ""), []))
	var treasures: Dictionary = _data("treasures")["planets"]
	_check("treasures.json.planets", treasures, _planets)
	for p: String in _planets:
		var dir := "planets/%s/" % p
		var hubs := HubPlan.entries(p)
		var ids := _column(hubs)
		var sites: Array = _sites[p]
		var file := "planets.json.verdance" if p == "verdance" else dir + "planet.json"
		var defaults := HubPlan.defaults(p)
		var prefabs := _column(SiteBuilders.sites_of(p))
		_fields(file + ".climate", PlanetCfg.entry(p).get("climate", {}), {"module": Economy.upgrade_defs})
		_fields(file + ".hub_defaults", defaults, {"build": defaults["yard"]})
		for hub: Dictionary in hubs:
			var at := "%s.hubs[%s]" % [file, hub["id"]]
			_fields(at, hub, {"prefab": prefabs})
			_fields(at + ".gift", hub.get("gift", {}), {"research": _research, "design": _column(_data("designs")["designs"])})
			for job: Dictionary in hub.get("chain", []):
				if job.get("do") == "build":
					_check(at + ".chain.build.id", job.get("id"), defaults["yard"])
		if p == "verdance":
			_check("base_looks.json.bases", _data("base_looks")["bases"], ids)
			_check("town_evenings.json.towns", _data("town_evenings")["towns"], ids)
		_fields(dir + "evenings.json", PlanetFiles.read(p, "evenings.json"), {"towns": ids})
		if FileAccess.file_exists("res://data/wakes/%s.json" % p):
			_check("wakes/%s.json" % p, _data("wakes/" + p), ids)
		var site_keys := sites.map(func(site: Variant) -> String: return str(int(site)))
		_check(dir + "base_lines.json", PlanetFiles.read(p, "base_lines.json"), site_keys)
		var odd := PlanetFiles.read(p, "odd_finds.json")
		for find_row: Dictionary in odd.get("finds", []):
			var at := dir + "odd_finds.json.finds[%s]" % find_row["id"]
			_fields(at, find_row, {"series": _column(odd.get("series", [])), "after": _column(odd["finds"])})
			if find_row.get("where") is float or find_row.get("where") is int:
				_check(at + ".where", find_row["where"], sites)
		var shared: Dictionary = treasures.get(p, {})
		_fields("treasures.json.planets." + p, shared, {"cd_sites": sites})
		for item: Dictionary in shared.get("treasures", []):
			_check("treasures.json.planets.%s.treasures[%s].site" % [p, item["id"]], item["site"], sites)
		for section: String in ["marks", "treasures"]:
			for item: Dictionary in PlanetFiles.read(p, section + ".json").get(section, []):
				_check("%s%s.json.%s[%s].site" % [dir, section, section, item["id"]], item["site"], sites)
		var folk: Dictionary = PlanetFiles.read(p, "road_folk.json").get("folk", {})
		for key: String in folk:
			_fields(dir + "road_folk.json.folk." + key, folk[key], {"from": sites, "to": sites})
		var tv := "visions" if p == "verdance" else dir + "visions"
		var cfg := _data(tv) if p == "verdance" else PlanetFiles.read(p, "visions.json")
		var visions := _column(cfg.get("visions", []))
		for slot: Dictionary in cfg.get("slots", []):
			_fields("%s.json.slots[site=%s]" % [tv, slot["site"]], slot, {"site": sites, "vision": visions})
	for file: String in DirAccess.get_files_at("res://data/parcels"):
		if file.ends_with(".json"):
			var parcel := _data("parcels/" + file.get_basename())
			_fields("parcels/" + file, parcel, {"from": _planets, "to": _planets, "base": _sites.get(parcel["to"], [])})


func test_songs_race_prizes_and_courses() -> void:
	# A song can be registered before its recording ships. A catalogue entry is enough here.
	var music := _data("songs")
	var songs := _column(music["songs"])
	var artists := _column(music["artists"])
	_fields("songs.json", music, {"main_theme": songs, "start": songs, "radio_disc": songs, "planets": _planets})
	_fields("songs.json.first_cd", music["first_cd"],
		{"song": songs, "bonus_track": songs, "planet": _planets, "old_start": songs})
	_check("album_waves.json", _data("album_waves"), songs)
	for artist: Dictionary in music["artists"]:
		_check("songs.json.artists[%s].home" % artist["id"], artist["home"], _planets)
	var races: Array = _data("races")["races"]
	var race_ids := _column(races)
	for song: Dictionary in music["songs"]:
		var at := "songs.json.songs[%s]" % song["id"]
		_fields(at, song, {"artist": artists, "group": _planets + ["story"], "found_on": _planets})
		var secret: String = song.get("secret", "")
		if secret.begins_with("race_"):
			_check(at + ".secret", secret.trim_prefix("race_"), race_ids)
		if secret.begins_with("egg_"):
			_check(at + ".secret", secret.trim_prefix("egg_"), _column(_data("eggs")["eggs"]))
	for p: String in _planets:
		_fields("songs.json.planets." + p, music["planets"].get(p, {}), {"songs": songs})
	var looks := _column(_data("robots")["tiers"], "look")
	var hats := _column(_data("style_parts")["options"]["head"])
	for race: Dictionary in races:
		var at := "races.json.races[%s]" % race["id"]
		_fields(at, race, {"planet": _planets, "after": race_ids})
		_fields(at + ".prize", race["prize"], {"head": hats, "song": songs})
		if race.has("robot"):
			_check(at + ".robot[0]", race["robot"][0], Economy.robots)
			_check(at + ".robot[1]", race["robot"][1], looks)
		var p: String = race["planet"]
		_check(at + ".course.site", race["course"]["site"], _sites.get(p, []))
		if p in _planets:
			_check(at + ".id", race["id"], _data("race_courses/" + p)["courses"])
			if race.has("weather"):
				_check(at + ".weather", race["weather"], _column(_data("weather/" + p)["spells"]))


func test_mix_and_effect_names() -> void:
	# Animal calls are installed on landing. Read their names without changing global audio.
	var calls := MadeSounds.group("animals")
	calls.merge(MadeSounds.group("native"))
	var cfg := _data("sound")
	var groups := {"bus_of": cfg["bus_of"], "sound_db": cfg["sound_db"], "min_gap_s": cfg["min_gap_s"]}
	for key: String in cfg["variety"]:
		if cfg["variety"][key] is Dictionary:
			groups["variety." + key] = cfg["variety"][key]
	for group: String in groups:
		for key: String in groups[group]:
			if not key.begins_with("_"):
				var cue := key.get_slice(":", key.get_slice_count(":") - 1)  # optional tag:sound
				assert_true(Audio.has_sound(cue) or calls.has(cue) or Audio._loops.has(cue), "sound.json.%s.%s" % [group, key])
	for group: String in ["bus_of", "bus_of_tag"]:
		for cue: String in cfg[group]:
			_check("sound.json.%s.%s" % [group, cue], cfg[group][cue], SoundCfg.BUSES)
	_check("sound.json.film_quiet.buses", cfg["film_quiet"]["buses"], SoundCfg.BUSES)
	for cue: String in cfg["film_quiet"]["sounds"]:
		assert_true(Audio.has_sound(cue), "sound.json.film_quiet.sounds " + cue)
	var files := ["sound_files"]
	for file: String in DirAccess.get_files_at(AreaSounds.DIR):
		if file.ends_with(".json"):
			files.append("sounds/" + file.get_basename())
	for file: String in files:
		_check(file + ".json.loops", _data(file).get("loops", []), _data(file)["sounds"])


func test_robot_and_story_effects() -> void:
	for trait_def: Dictionary in _data("robot_parts")["traits"]:
		assert_true(Audio.has_sound(trait_def["beep"]),
			"robot_parts.json.traits[%s].beep = %s" % [trait_def["id"], trait_def["beep"]])
	for item: Dictionary in _data("planets/anvil/fun/finds")["finds"]:
		var at := "planets/anvil/fun/finds.json.finds[%s]" % item["id"]
		_check(at + ".site", item["site"], _sites["anvil"])
		if item.has("sound"):
			assert_true(Audio.has_sound(item["sound"]), at + ".sound " + str(item["sound"]))
	var film := _data("planets/ochre/finish_shots")
	_check("planets/ochre/finish_shots.json.robots.type", _column(film["robots"], "type"), Economy.robots)
	for cue: Array in film["sfx"]:
		# The score director handles "sting:" separately.
		if not str(cue[1]).begins_with("sting:"):
			assert_true(Audio.has_sound(cue[1]), "planets/ochre/finish_shots.json.sfx " + str(cue[1]))
	for cue: Array in _data("planets/rime/finish")["sounds"]:
		assert_true(Audio.has_sound(cue[1]), "planets/rime/finish.json.sounds " + str(cue[1]))
		if cue[3] != "":
			assert_true(Audio.has_sound(cue[3]), "planets/rime/finish.json.sounds fallback " + str(cue[3]))


func test_models_in_recipes_biomes_and_loading_lists() -> void:
	var models: Array = _data("assets")["polyhaven_models"]
	for model: String in models:
		assert_true(AssetLib.has_model(model), "assets.json.polyhaven_models " + model)
	for part: Dictionary in _data("parts")["types"]:
		_check("parts.json.types[%s].model" % part["id"], part["model"], models)
	var junk := _data("junk")
	for plant: Dictionary in _data("plants")["species"]:
		_fields("plants.json.species[%s]" % plant["id"], plant,
			{"model": models, "biomes": junk["biomes"], "requires_research": _research})
	for kind: Dictionary in junk["types"]:
		_check("junk.json.types[%s].models" % kind["id"], _column(kind["models"]), models)
	_check("junk.json.landmark_scenery", junk["landmark_scenery"], models)
	var landmarks := _column(junk["landmarks"])
	_check("junk.json.landmarks", landmarks, models)
	for biome: String in junk["biomes"]:
		var cfg: Dictionary = junk["biomes"][biome]
		var at := "junk.json.biomes." + biome
		var local := _column(cfg.get("landmarks", []))
		landmarks.append_array(local)
		_check(at + ".landmarks", local, models)
		_fields(at, cfg, {"horizon": models, "models": Economy.junk_types, "shore": Economy.junk_types})
		for source: String in ["models", "shore"]:
			for kind: String in cfg.get(source, {}):
				_check(at + "." + source + "." + kind, _column(cfg[source][kind]), models)
	_check("codex.json.landmarks", _data("codex")["landmarks"], landmarks)
	_fields("junk_looks.json", _data("junk_looks"), {"looks": models, "street_stride": models})
	var piles := _data("trash_piles")
	_check("trash_piles.json.true_size", piles["true_size"], models)
	for kind: String in piles["kinds"]:
		var pile: Dictionary = piles["kinds"][kind]
		var at := "trash_piles.json.kinds." + kind
		_fields(at, pile, {"draws": Economy.junk_types, "sound": MaterialSynth.MATERIALS})
		_fields(at + ".wreck", pile.get("wreck", {}), {"model": models})
		for fill: Array in pile["fill"]:
			_check(at + ".fill", fill[0], models)
	var lists := {"preload_models.json": _data("preload_models"), "orbit_preload.json": _data("orbit_preload")}
	for p: String in _planets:
		lists["planets/%s/preload.json" % p] = PlanetFiles.read(p, "preload.json")
	for file: String in lists:
		for entry: String in lists[file].get("models", []):
			if entry.begins_with("tex:"):
				assert_true(ResourceLoader.exists(entry.substr(4)), file + ".models " + entry)
			else:
				var model := entry.trim_prefix("lite:").trim_prefix("part:").get_slice("@", 0).get_slice("::", 0)
				_check(file + ".models " + entry, model, models)


func test_collection_and_achievement_references() -> void:
	var codex := _data("codex")
	var species := _column(_data("fauna")["species"])
	for p: String in _planets:
		var dir := "planets/%s/" % p
		var fauna := PlanetFiles.read(p, "fauna.json")
		_fields(dir + "fauna.json", fauna, {"not_here": species, "looks": species})
		_fields("plants.json.planets." + p, _data("plants")["planets"].get(p, {}),
			{"never": _plants, "as": _data("junk")["biomes"]})
	_fields("codex.json", codex, {"robots": Economy.robots, "junk": Economy.junk_types, "animals": species,
		"plants": _plants, "shards": _column(_data("shards")["shards"])})
	var conditions := {"codex": _column(codex["categories"]) + ["*"], "junk_kg": Economy.junk_types.keys() + ["*"],
		"research_id": _research, "bases": _planets}
	for award: Dictionary in _data("achievements")["achievements"]:
		var at := "achievements.json.achievements[%s]" % award["id"]
		_fields(at, award, {"planet": _planets})
		var cond: Dictionary = award["cond"]
		_fields(at + ".cond", cond, {"on": _planets})
		if conditions.has(cond["type"]):
			_check(at + ".cond.key", cond.get("key"), conditions[cond["type"]])
	var eggs := _column(_data("eggs")["eggs"])
	for exhibit: Dictionary in _data("museum")["exhibits"]:
		var at := "museum.json.exhibits[%s]" % exhibit["id"]
		_check(at + ".planet", exhibit["planet"], _planets + ["all"])
		if exhibit["kind"] in ["egg", "egg_parts", "relic"]:
			_check(at + ".ref", exhibit.get("ref"), _data("homeward")["relics"] if exhibit["kind"] == "relic" else eggs)

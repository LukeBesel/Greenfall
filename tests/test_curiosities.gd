extends GutTest
## Codex Curiosities page data (systems/codex.gd), wilderness-only eggs (story/eggs.gd) and the
## biome junk sets for wilderness districts (data/junk.json "biomes", planet/hex_field.gd).

var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary
var _income: Array[Vector2]


class Yard extends Node:
	var patch := Node3D.new()
	var wren := Wren.new()


func before_each() -> void:
	DevHooks.args["close-planets"] = true  # [planets] these checks are the one-planet release's: every planet after Verdance shut
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = GameState.currencies.duplicate()
	_income = GameState._income_log
	GameState._income_log = []
	GameState.flags = {}
	GameState.currencies = {}


func after_each() -> void:
	DevHooks.args.erase("close-planets")
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur
	GameState._income_log = _income


func _egg_data() -> Array:
	var defs: Dictionary = {}
	var order: Array[String] = []
	for e: Dictionary in Economy.read_json("res://data/eggs.json")["eggs"]:
		defs[str(e["id"])] = e
		order.append(str(e["id"]))
	return [order, defs]


func test_curiosities_list_every_egg_with_hint_and_found_state() -> void:
	var list: Array[Dictionary] = Codex.curiosities()
	# [one planet] The ones that lie on other worlds are not listed while those planets are closed
	# (tests/test_one_planet.gd has the open case).
	var away: int = Codex.egg_defs().filter(func(e: Dictionary) -> bool: return str(e.get("where", "")) == "new_world").size()
	if not GameState.orbit.is_empty():
		away += 3  # frontier sites on Ochre, Rime and Tidewell
	assert_true(Homeward.next_closed())
	assert_eq(list.size(), Codex.egg_defs().size() - away)
	assert_eq(Codex.curiosities_total(), list.size())
	assert_gte(list.size(), 27, "at least 10 new eggs on top of the first 17")
	for c: Dictionary in list:
		assert_ne(str(c["hint"]), "", str(c["id"]) + " has a hint for the Codex")
		assert_ne(str(c["lore"]), "", str(c["id"]) + " has flavour text")
		assert_false(bool(c["found"]))
	assert_eq(Codex.curiosities_found(), 0)
	GameState.flags["egg_campfire"] = true
	GameState.flags["eggs_found"] = ["campfire"]
	var after: Array[Dictionary] = Codex.curiosities()
	var camp: Dictionary = after.filter(func(c: Dictionary) -> bool: return c["id"] == "campfire")[0]
	assert_true(bool(camp["found"]))
	assert_string_contains(str(camp["where"]), "Wilderness")
	assert_eq(Codex.curiosities_found(), 1)


func test_chain_eggs_report_parts_progress() -> void:
	GameState.flags["egg_gnomes_parts"] = [0, 2]
	var g: Dictionary = Codex.curiosities().filter(func(c: Dictionary) -> bool: return c["id"] == "gnomes")[0]
	assert_eq(int(g["parts"]), 5)
	assert_eq(int(g["parts_seen"]), 2)


func test_new_eggs_have_props_and_wren_lines() -> void:
	var wren: Dictionary = Economy.read_json("res://data/wren_lines.json")
	var wild: int = 0
	for e: Dictionary in Codex.egg_defs():
		var id: String = str(e["id"])
		assert_true(wren.has("egg_" + id), id + " has WREN lines")
		var node: Node3D = EggProps.build(str(e["kind"]), 0)
		assert_true(node.get_child_count() > 1 or node.get_child(0).name == "Anim", id + " has its own prop (not the fallback box)")
		node.free()
		if str(e.get("where", "")) == "wild":
			wild += 1
	assert_gte(wild, 4, "some eggs only live in wilderness bases")


func test_wild_eggs_only_in_wilderness_districts() -> void:
	var d: Array = _egg_data()
	var order: Array[String] = d[0]
	var defs: Dictionary = d[1]
	for seed_v: int in [101, 2024, 9999]:
		var city: Array[String] = EasterEggs.district_eggs(order, defs, 5, seed_v, 10)
		assert_eq(city.size(), 10)
		for id: String in city:
			assert_ne(str(defs[id].get("where", "")), "wild", "no wild egg %s in a city" % id)
		var wild: Array[String] = EasterEggs.district_eggs(order, defs, 28, seed_v, 10, true, "dust_dunes", 4)
		assert_eq(wild.size(), 10)
		var n_wild: int = wild.filter(func(id: String) -> bool: return str(defs[id].get("where", "")) == "wild").size()
		assert_eq(n_wild, 4)
		assert_true("parking" in wild, "the dunes always get their biome's egg")
		assert_eq(wild, EasterEggs.district_eggs(order, defs, 28, seed_v, 10, true, "dust_dunes", 4), "deterministic")
	# Old Town keeps its starter set.
	assert_eq(EasterEggs.district_eggs(order, defs, 0, 4471, 10).size(), 12)


func test_biome_sets_reference_real_models() -> void:
	# A visit to another planet can register extra procedural meshes in
	# Economy. Test every authored wilderness entry here and the dynamic
	# registrations against their own planet definitions in test_planet_junk.
	var wilderness: Dictionary = Economy.read_json("res://data/junk.json")["biomes"]
	assert_false(wilderness.is_empty())
	for b: String in wilderness:
		assert_true(Economy.biome_sets.has(b), b + " is registered")
		assert_true(b in PlanetData.BIOMES, b + " is a planet biome")
		var bs: Dictionary = Economy.biome_set(b)
		assert_eq(bs, wilderness[b], b + " still uses its own authored models")
		for t: String in bs.get("models", {}):
			assert_true(Economy.junk_types.has(t), "%s: junk type %s exists" % [b, t])
			for m: Dictionary in bs["models"][t]:
				assert_true(AssetLib.has_model(str(m["id"])), "%s: model %s" % [b, m["id"]])
		for l: Dictionary in Economy.landmarks_for(b):
			assert_true(AssetLib.has_model(str(l["id"])), "%s: landmark %s" % [b, l["id"]])
		for h: String in bs.get("horizon", []):
			assert_true(AssetLib.has_model(h), "%s: horizon prop %s" % [b, h])


func test_biome_junk_keeps_piece_count_and_types() -> void:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	var plain := HexField.new(5, 3.2, 7007, CityLayout.new(7007, 150.0, true))
	plain.generate(types, Vector2i(6, 12))
	var dunes := HexField.new(5, 3.2, 7007, CityLayout.new(7007, 150.0, true))
	dunes.biome = "dust_dunes"
	dunes.biome_set = Economy.biome_set("dust_dunes")
	dunes.generate(types, Vector2i(6, 12))
	assert_eq(dunes.piece_count(), plain.piece_count(), "saves (alive bits) stay compatible")
	var changed: int = 0
	for pid: int in plain.piece_count():
		assert_eq(dunes.piece_type[pid], plain.piece_type[pid])
		assert_eq(dunes.piece_pos[pid], plain.piece_pos[pid])
		if dunes.piece_model[pid] != plain.piece_model[pid]:
			changed += 1
	@warning_ignore("integer_division")
	assert_gt(changed, plain.piece_count() / 10, "the dunes look different")
	# A saved plain field still applies to the biome field.
	assert_true(dunes.apply_dict(plain.to_dict()))
	assert_eq(Economy.landmarks_for("dust_dunes"), Economy.biome_set("dust_dunes")["landmarks"])
	assert_eq(Economy.landmarks_for(""), Economy.landmarks)


func test_codex_lists_biome_landmarks() -> void:
	assert_false(Codex.entry("landmarks:old_drill_press").is_empty())
	assert_false(Codex.entry("landmarks:ocean_buoy").is_empty())


func test_hopscotch_walk_by_pays_once_and_leaves_the_briefing_alone() -> void:
	GameState.flags = {"signal_tower": 1, "egg_mural": true, "eggs_found": ["mural"]}
	GameState.stats["eggs_found"] = 1.0
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.add_child(yard.patch)
	yard.add_child(yard.wren)
	yard.wren.set_process(false)  # Hold the flight briefing in the radio queue.
	yard.wren.speak("Flight briefing")
	var eggs := EasterEggs.new()
	eggs.defs = _egg_data()[1]
	eggs.world = yard
	yard.add_child(eggs)
	eggs.set_process(false)
	var chalk := Node3D.new()
	eggs.add_child(chalk)
	yard.patch.position = Vector3.UP * 10.0
	chalk.position = yard.patch.position
	eggs.placed.append({"id": "hopscotch", "kind": "hopscotch", "def": eggs.defs["hopscotch"], "node": chalk})
	watch_signals(EventBus)
	eggs._process(0.16)
	eggs._process(0.16)
	var receipt := tr("Curiosity found: %s  (%d / %d)   %s") % [tr("Hopscotch"), 2, Codex.curiosities_total(), L10nFmt.reward("cubes", 400)]
	assert_signal_emit_count(EventBus, "toast", 1)
	assert_signal_emitted_with_parameters(EventBus, "toast", [receipt, "goal"])
	assert_false(Subtitles.cut(receipt, "goal"))
	assert_signal_emit_count(EventBus, "easter_egg_found", 1)
	assert_eq(GameState.get_currency("cubes").to_float(), 400.0)
	assert_eq(GameState.stats["eggs_found"], 2.0)
	assert_eq(GameState.flags["eggs_found"], ["mural", "hopscotch"])
	assert_true(EasterEggs.is_found("hopscotch"))
	await wait_seconds(2.7)  # Past the delayed WREN response for deliberate interactions.
	assert_eq(yard.wren.queued(), 1, "Only the flight briefing should be waiting")


func test_rekindling_the_campfire_keeps_its_story_toast() -> void:
	var eggs := EasterEggs.new()
	eggs.defs = _egg_data()[1]
	add_child_autofree(eggs)
	watch_signals(EventBus)
	eggs.found("campfire")
	assert_signal_emitted_with_parameters(EventBus, "toast", [tr(str(eggs.defs["campfire"]["toast"])), "story"], 0)


func test_wild_egg_found_counts_for_achievement() -> void:
	var eggs := EasterEggs.new()
	for e: Dictionary in Codex.egg_defs():
		eggs.defs[str(e["id"])] = e
	add_child_autofree(eggs)
	eggs.found("cairn")
	assert_eq(GameState.flags.get("eggs_wild", []), ["cairn"])
	assert_almost_eq(Achievements.value_of({"type": "list", "key": "eggs_wild"}), 1.0, 0.001)
	assert_gt(GameState.get_currency("cubes").to_float(), 0.0, "[money] trinket rewards pay cubes now")


## Finds of earlier planets are kept as flags.museum_eggs. The receipt must count them like the
## Codex page does, and the closing line comes with the last one of the whole journey.
func test_the_receipt_counts_the_finds_of_every_planet() -> void:
	DevHooks.args.erase("close-planets")
	var all: Array = Codex.curiosities().map(func(c: Dictionary) -> String: return str(c["id"]))
	all.erase("hopscotch")
	GameState.flags = {"museum_eggs": all}
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.add_child(yard.patch)
	yard.add_child(yard.wren)
	yard.wren.set_process(false)
	var eggs := EasterEggs.new()
	eggs.defs = _egg_data()[1]
	eggs.world = yard
	yard.add_child(eggs)
	eggs.set_process(false)
	var said: Array[String] = []
	var hear := func(text: String, _kind: String) -> void: said.append(text)
	EventBus.toast.connect(hear)
	eggs.found("hopscotch")
	Engine.time_scale = 20.0
	await get_tree().create_timer(7.0, false).timeout
	Engine.time_scale = 1.0
	EventBus.toast.disconnect(hear)
	var n: int = Codex.curiosities_total()
	assert_eq(Codex.curiosities_found(), n)
	assert_true(said.any(func(t: String) -> bool: return t.contains("(%d / %d)" % [n, n])), "same count as the Codex: %s" % [said])
	assert_eq(said.count(tr("Every curiosity on the list is found.")), 1)

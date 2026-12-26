extends GutTest
## A return visit to Rime. Keep the original order, the letter, the old world positions
## and the two Museum awards. The story gate itself is shared with the other planets.

const PID := "rime"
const WORDS := "res://tools/words/new/astra-return-finds-rime.json"
const Model := preload("res://tests/support/model_check.gd")
const LETTER := ["thermos", "mitten", "pocket_thermometer"]
const OLD := ["bite_bell", "knitted_tongs", "warm_drill_bit", "coat_hanger", "cold_recorder",
	"stuck_saw", "pipe_toast_rack", "memo_spike", "engine_bottle", "saved_peaches", "coffee_timer",
	"road_draughts", "last_slate"]
const RETURNS := ["halt_lamp_glass", "winch_spanner", "meltwater_sample", "ferry_compass"]
const SITES := [11, 2, 4, 13]
const KINDS := ["glow_shard", "lucky_spanner", "rain_jar", "brass_compass"]


class World extends Node3D:
	var field: SphereField
	var objectives: Objectives
	var interactables: Interactables
	var patch: Node3D


class Here extends Treasures:
	func _planet_id() -> String:
		return "rime"


var _was: Dictionary


func before_each() -> void:
	_was = {"flags": GameState.flags, "stats": GameState.stats, "profile": CradleMode.profile, "planet": PlanetCfg.current,
		"radius": JunkCube.planet_radius}
	GameState.flags = {}
	GameState.stats = {}
	CradleMode.profile = CradleMode.from_dict({"homeward": {"pct": {"rime": 1.0}, "whole_cells": true}})
	PlanetCfg.current = PID


func after_each() -> void:
	JunkCube.planet_radius = _was["radius"]
	PlanetCfg.current = _was["planet"]
	CradleMode.profile = _was["profile"]
	GameState.stats = _was["stats"]
	GameState.flags = _was["flags"]


func _ids(rows: Array) -> Array:
	return rows.map(func(d: Dictionary) -> String: return str(d["id"]))


func test_the_four_come_after_the_original_thirteen_and_outside_the_letter() -> void:
	assert_eq(_ids(Treasures.list(PID)), LETTER)
	assert_eq(_ids(Treasures.others(PID)), OLD + RETURNS)
	for id: String in LETTER + OLD:
		assert_false(Treasures.def(id).has("after_story"), id)
	for i: int in RETURNS.size():
		var id: String = RETURNS[i]
		var d := Treasures.def(id)
		assert_eq(Treasures.planet_of(id), PID)
		assert_eq(d.get("after_story"), true, id)
		assert_eq(int(d["site"]), SITES[i], id)
		assert_eq(d["kind"], KINDS[i], id)
		assert_eq(d["reveal"], "clean", id)
		assert_eq((d["near"] as Array).size(), 2)
		assert_string_contains(str(d["hint"]), "After Rime's story,")
		assert_string_contains(str(d["hint"]), str(HubPlan.entry(PID, SITES[i])["name"]))
		assert_lt(str(d["note"]).length(), 120)
		assert_true(Treasures.keep(id))
	assert_eq(Treasures.found_on(PID), 0)
	assert_true(Treasures.set_doc(PID).is_empty())


func test_the_notes_and_short_replies_have_six_translations() -> void:
	var words: Dictionary = {}
	if FileAccess.file_exists(WORDS):
		words = JSON.parse_string(FileAccess.get_file_as_string(WORDS))
	for locale: String in ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		var po: Translation = load("res://locale/%s.po" % locale)
		for id: String in RETURNS:
			var d := Treasures.def(id)
			for key: String in ["name", "owner", "hint", "note", "juno"]:
				var line := str(d[key])
				var translated := str(po.get_message(line))
				if translated.is_empty():
					translated = str((words.get(line, {}) as Dictionary).get(locale, ""))
				assert_ne(translated, "", "%s %s %s" % [locale, id, key])
				if key == "juno":
					assert_lt(maxi(line.length(), translated.length()), 70, id)


func test_all_seventeen_fit_and_the_return_finds_have_ground_models() -> void:
	var hall := Museum.size(PID)
	var slots := Museum.case_slots(Museum.THINGS, hall.x, hall.y, PID)
	assert_eq(_ids(slots), OLD + RETURNS)
	for i: int in slots.size():
		var at: Vector3 = (slots[i]["at"] as Transform3D).origin
		assert_true(absf(at.x) < hall.x * 0.5 and at.z > -hall.y and at.z < 0.0 and at.y < MuseumHall.WALL_H)
		assert_gt((slots[i]["room"] as Vector3).x, 0.0)
		for j: int in i:
			assert_gt(at.distance_to((slots[j]["at"] as Transform3D).origin), 0.25)
	for id: String in RETURNS:
		assert_eq(Museum.exhibit(id)["id"], "things_rime")
		var kind := str(Treasures.def(id)["kind"])
		var model := TreasureProps.build(kind)
		assert_true(model.has_meta("made"), id)
		var box: AABB = Model.measure(model)["box"]
		assert_between(box.position.y, -0.035, 0.025, id)
		assert_between(box.end.y * Treasures.WORLD_SCALE, 0.1, 0.7, id)
		model.free()


## One survey, without the globe's render meshes, as in test_rime_ice_suns_ground.
func _survey() -> OrbitPlanet:
	var spec := GlobeSpec.of(PID)
	var freq := int(spec["frequency"])
	var g: OrbitPlanet = autofree(OrbitPlanet.new())
	g.spec = spec
	g.planet_id = PID
	g.seed_value = int(spec["seed"])
	g.mix = PlanetCfg.block(PID, "mix")
	g.grid = SphereGrid.for_freq(freq, GlobeSpec.HEX_M)
	g.planet = PlanetData.new(g.seed_value, maxi(SphereGrid.level_of_freq(freq), 0), GlobeSpec.HEX_M, GeoSphere.from_grid(g.grid))
	g.planet.mix = g.mix
	g.planet.generate()
	var heights := g.planet.elevation.duplicate()
	heights.sort()
	g.terrain = SphereTerrain.new(g.grid, g.seed_value)
	var sea: float = heights[int(heights.size() * float(g.mix.get("water_fraction", 0.25)))]
	g.terrain.set_cell_elevation(g.planet.elevation, 14.0, sea)
	g.cells = SphereCells.new(g.planet.cell_count())
	g.cells.junk = g.planet.junk.duplicate()
	g.cells.state = g.planet.state.duplicate()
	g.cells.biome = g.planet.biome.duplicate()
	g._place_hubs(int(spec["hub_count"]), true)
	g.cells.refresh_all()
	g.field = SphereField.new(g.grid, g.terrain, g.cells, g.seed_value)
	g.outskirts_keep_out()
	return g


func _frame(g: OrbitPlanet, w: World, hub: int) -> Here:
	var frame := Here.new()
	frame.world = w
	frame.hub_index = hub
	frame.planet = PID
	w.add_child(frame)
	frame.set_process(false)
	frame.global_transform = g.sites[hub]["transform"]
	frame.frame_cells = g.grid.cells_around(int(g.sites[hub]["cell"]), SiteManager.REGION_RINGS)
	return frame


## Make the old plan, including a CD if one shipped at this base. The original finds
## were placed on dirty ground. Their positions must survive cleaning and a JSON reload.
func _old_spots(g: OrbitPlanet, w: World, hub: int, spots: Dictionary) -> void:
	var frame := _frame(g, w, hub)
	var avoid: Array[Vector3] = [Vector3.ZERO]
	var k := 0
	for d: Dictionary in Treasures.all(PID) + Treasures.cds(PID):
		if int(d.get("site", -1)) != hub or d["id"] in RETURNS:
			continue
		var p := frame._plan(g.field, d, avoid, float(Treasures.cfg()["min_spawn_m"]), k)
		assert_false(p.is_empty(), str(d["id"]))
		if p.is_empty():
			continue
		var at: Vector3 = p["pos"]
		spots[d["id"]] = {"hub": hub, "hex": p["hex"], "pos": [at.x, at.y, at.z], "yaw": p["yaw"]}
		avoid.append(at)
		k += 1
	assert_gt(k, 0)
	frame.free()


func test_return_to_four_clean_bases_from_a_finished_save() -> void:
	var g := _survey()
	var w := World.new()
	add_child_autofree(w)
	w.field = g.field
	JunkCube.planet_radius = g.terrain.R
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	w.patch = Node3D.new()
	w.add_child(w.patch)
	w.objectives = autofree(Objectives.new())
	w.objectives.world = w
	w.objectives.chain = [{"id": "rime_exit"}]
	w.objectives.step = 1
	var spots: Dictionary = {}
	for hub: int in SITES:
		_old_spots(g, w, hub, spots)
	GameState.flags = {"treasure_spots": spots, "treasures": LETTER + OLD, "treasures_set_rime": true,
		"museum_built": true, "museum_rime": true, "museum_complete": true}
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var old: Dictionary = GameState.flags["treasure_spots"].duplicate(true)
	var letter := Treasures.set_doc(PID)
	assert_false(letter.is_empty())
	g.field.hex_clean.fill(1)
	for i: int in RETURNS.size():
		var id: String = RETURNS[i]
		var frame := _frame(g, w, SITES[i])
		frame.setup()
		var found := false
		for e: Dictionary in frame.placed:
			if e["id"] != id:
				continue
			assert_false(found, id)
			found = true
			var n: Node3D = e["node"]
			assert_true(n.visible, id)
			var at := n.global_position
			w.patch.global_position = at + at.normalized() * 0.8
			assert_string_contains(w.interactables.prompt(w.patch.global_position), tr(str(e["def"]["name"])))
			assert_eq(TargetReach.for_field(g.field).reach(at), "", id)
			assert_false(g.field.is_water(int(e["hex"])), id)
			assert_almost_eq(at.distance_to(g.terrain.ground(at.normalized())), 0.0, 0.05, id)
			assert_lte(Vector2(n.position.x, n.position.z).length(), HubFrame.SLEEP_M - 20.0, id)
			for prior: String in old:
				var saved := frame._saved_spot(old, prior)
				if not saved.is_empty():
					assert_gt(n.position.distance_to(saved["pos"]), 4.9, id + " and " + prior)
		assert_true(found, id)
		assert_has(GameState.flags["treasure_spots"], id)
		frame.free()
		assert_true(Treasures.keep(id))
		GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
		assert_false(Treasures.keep(id))
		frame = _frame(g, w, SITES[i])
		frame.setup()
		assert_false(id in _ids(frame.placed), id)
		frame.free()
	for prior: String in old:
		assert_eq_deep(GameState.flags["treasure_spots"][prior], old[prior])
	assert_eq(Treasures.found_ids(), LETTER + OLD + RETURNS)
	assert_eq(int(GameState.stats["treasures_found"]), 4)
	assert_eq(Treasures.others_tally(PID), Vector2i(17, 17))
	assert_eq(Museum.progress(Museum.exhibit("things_rime")), Vector2i(17, 17))
	assert_eq_deep(Treasures.set_doc(PID), letter)
	assert_true(GameState.flags["treasures_set_rime"])
	assert_true(Homeward.restored(Homeward.planet_index(PID)))
	assert_false(Museum.check_planet(PID))
	assert_false(Museum.check_complete())
	assert_true(GameState.flags["museum_rime"] and GameState.flags["museum_complete"])

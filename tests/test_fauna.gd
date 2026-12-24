extends GutTest
## [wild] Spawn rules for the ambient animals (fauna/fauna_rules.gd, data/fauna.json), meshes,
## and the persisted bits of fauna/fauna.gd (sightings, photos, the adopted cat).

class FakeWorld:
	extends Node
	var field: HexField
	var intro: Intro
	var hub_index: int = 0

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


func _ctx(level: int, extra: Dictionary = {}) -> Dictionary:
	var c: Dictionary = {"hex": 7, "level": level, "hub": false, "water": false, "shore": false, "clean": level >= 1,
		"removed": 1.0 if level >= 1 else 0.3, "locked": false, "edge": false, "near_level": level}
	c.merge(extra, true)
	return c


func test_city_cats_and_birds_need_clean_ground() -> void:
	var cat: Dictionary = FaunaRules.def("cat")
	assert_false(FaunaRules.suits(cat, _ctx(0), ["city"], false), "no cats on junk")
	assert_true(FaunaRules.suits(cat, _ctx(1), ["city"], false))
	assert_true(FaunaRules.suits(cat, _ctx(-1, {"hub": true, "clean": true, "near_level": 1, "area": 0.5}), ["city"], false), "cats like the base yard")
	assert_false(FaunaRules.suits(cat, _ctx(1), ["wild"], false), "stray cats are a city thing")
	assert_true(FaunaRules.suits(FaunaRules.def("pigeon"), _ctx(1), ["city"], true), "pigeons stay at night, asleep on a perch (FaunaLife roost)")


func test_rats_live_in_junk_and_leave_as_it_is_cleaned() -> void:
	var rat: Dictionary = FaunaRules.def("rat")
	assert_true(FaunaRules.suits(rat, _ctx(0, {"removed": 0.1}), ["city"], false))
	assert_false(FaunaRules.suits(rat, _ctx(1), ["city"], false), "gone once clean")
	assert_false(FaunaRules.suits(rat, _ctx(0, {"removed": 0.95}), ["city"], false), "gone when nearly clean")
	# Count thins out with cleaning (same hex, same seed).
	var most: int = 0
	var less: int = 0
	for h: int in 40:
		most += FaunaRules.count_for(rat, _ctx(0, {"hex": h, "removed": 0.0}), ["city"], false, 11)
		less += FaunaRules.count_for(rat, _ctx(0, {"hex": h, "removed": 0.7}), ["city"], false, 11)
	assert_gt(most, 0)
	assert_lt(less, most)


func test_green_levels_bring_their_animals() -> void:
	var regs: Array = ["city"]
	assert_false(FaunaRules.suits(FaunaRules.def("rabbit"), _ctx(2), regs, false))
	assert_true(FaunaRules.suits(FaunaRules.def("rabbit"), _ctx(3), regs, false), "rabbits at Growing")
	var deer: Dictionary = FaunaRules.def("deer")
	assert_false(FaunaRules.suits(deer, _ctx(3, {"edge": true}), regs, false))
	var inner: int = 0
	var rim: int = 0
	for h: int in 400:
		inner += 1 if FaunaRules.count_for(deer, _ctx(4, {"edge": false, "hex": h}), regs, false, 5) > 0 else 0
		rim += 1 if FaunaRules.count_for(deer, _ctx(4, {"edge": true, "hex": h}), regs, false, 5) > 0 else 0
	assert_between(inner, 1, rim / 3, "deer keep to the edges, a few live inland (\"inland\")")
	assert_true(FaunaRules.suits(deer, _ctx(4, {"edge": true}), regs, false))
	assert_true(FaunaRules.suits(FaunaRules.def("fox"), _ctx(4), regs, false))
	assert_true(FaunaRules.suits(FaunaRules.def("bee"), _ctx(4), regs, false))
	assert_false(FaunaRules.suits(FaunaRules.def("songbird"), _ctx(4), regs, false))
	assert_true(FaunaRules.suits(FaunaRules.def("songbird"), _ctx(5), regs, false), "songbirds at Thriving")
	assert_false(FaunaRules.suits(FaunaRules.def("firefly"), _ctx(5), regs, false), "fireflies only at night")
	assert_true(FaunaRules.suits(FaunaRules.def("firefly"), _ctx(5), regs, true))


func test_water_animals_need_a_clean_lake() -> void:
	var regs: Array = ["city"]
	var lake: Dictionary = _ctx(-1, {"water": true, "clean": true, "near_level": 1})
	var murky: Dictionary = _ctx(-1, {"water": true, "clean": false, "near_level": 1})
	assert_true(FaunaRules.suits(FaunaRules.def("fish"), lake, regs, false))
	assert_false(FaunaRules.suits(FaunaRules.def("fish"), murky, regs, false))
	assert_false(FaunaRules.suits(FaunaRules.def("duck"), lake, regs, false), "ducks want a green shore")
	lake["near_level"] = 2
	assert_true(FaunaRules.suits(FaunaRules.def("duck"), lake, regs, false))
	assert_false(FaunaRules.suits(FaunaRules.def("frog"), _ctx(3), regs, false), "frogs only on shores")
	assert_true(FaunaRules.suits(FaunaRules.def("frog"), _ctx(3, {"shore": true}), regs, false))
	assert_false(FaunaRules.suits(FaunaRules.def("rabbit"), lake, regs, false), "no rabbits in the lake")
	# Clearer water, bigger schools.
	var fish: Dictionary = FaunaRules.def("fish")
	var dim: int = 0
	var clear: int = 0
	for h: int in 20:
		lake["hex"] = h
		dim += FaunaRules.count_for(fish, lake, regs, false, 3, 0.0)
		clear += FaunaRules.count_for(fish, lake, regs, false, 3, 1.0)
	assert_gt(clear, dim)


func test_frontier_biomes_have_their_own_animals() -> void:
	assert_eq(str(FaunaRules.regions("")), str(["city"]))
	assert_true("wild_dust" in FaunaRules.regions("dust_dunes"))
	var dust: Array = FaunaRules.regions("dust_flats")
	assert_true(FaunaRules.suits(FaunaRules.def("lizard"), _ctx(1), dust, false))
	assert_true(FaunaRules.suits(FaunaRules.def("fennec"), _ctx(2), dust, false))
	assert_false(FaunaRules.suits(FaunaRules.def("deer"), _ctx(5, {"edge": true}), dust, false), "no deer in the desert")
	var port: Array = FaunaRules.regions("frozen_port")
	assert_true(FaunaRules.suits(FaunaRules.def("seal"), _ctx(1, {"shore": true, "locked": true}), port, false), "seals on the ice")
	assert_false(FaunaRules.suits(FaunaRules.def("arctic_fox"), _ctx(1), port, false))
	assert_true(FaunaRules.suits(FaunaRules.def("arctic_fox"), _ctx(2), port, false))
	assert_true(FaunaRules.suits(FaunaRules.def("gull"), _ctx(1), port, false))
	var sunk: Array = FaunaRules.regions("sunken_city")
	assert_true(FaunaRules.suits(FaunaRules.def("turtle"), _ctx(-1, {"water": true, "clean": true}), sunk, false))
	assert_true(FaunaRules.suits(FaunaRules.def("heron"), _ctx(1, {"shore": true}), sunk, false))
	assert_false(FaunaRules.suits(FaunaRules.def("cat"), _ctx(1), sunk, false))
	# The Cradle's cranes are district-wide.
	var plan: Array = FaunaRules.plan([], FaunaRules.regions("cradle_landing"), false, 5)
	var cranes: int = 0
	for e: Dictionary in plan:
		if e["sp"] == "crane":
			cranes += int(e["n"])
	assert_between(cranes, 4, 5)


## The last Museum wants a photo of every animal, so each one has to live somewhere in the campaign.
func test_every_animal_has_a_planet_to_live_on() -> void:
	var tags: Array = ["coast"]  # added at any base by the sea
	for k: int in Homeward.planets().size():
		var pid: String = str(Homeward.planet_def(k)["id"])
		tags.append_array(FaunaRules.regions(str(PlanetLook.junk(pid).get("biome", ""))))
		for hub: int in SphereWork.hub_count(pid):
			tags.append_array(FaunaRules.planet_regions(pid, hub))
	for d: Dictionary in FaunaRules.defs():
		assert_true(FaunaRules.in_region(d, tags), "%s lives on one of the planets" % d["id"])
	assert_true("cradle_landing" in FaunaRules.planet_regions("verdance", 4), "the old landing field")
	assert_eq(FaunaRules.planet_regions("verdance", 0), [] as Array[String])
	var turtle: Dictionary = FaunaRules.def("turtle")
	var sunk: Array = FaunaRules.planet_regions("tidewell", 0)
	assert_true(FaunaRules.suits(turtle, _ctx(-1, {"water": true, "clean": false, "sea": true, "sea_clean": true}), sunk, false), "Tidewell has only the sea to swim in")
	assert_false(FaunaRules.suits(turtle, _ctx(-1, {"water": true, "clean": true, "sea": true, "sea_far": true}), sunk, false), "close to land")
	assert_false(FaunaRules.suits(FaunaRules.def("duck"), _ctx(-1, {"water": true, "clean": true, "sea": true, "near_level": 5}), ["city"], false))
	var field: Array = FaunaRules.planet_regions("verdance", 4)
	var is_crane := func(e: Dictionary) -> bool: return e["sp"] == "crane"
	assert_false(FaunaRules.plan([_ctx(0), _ctx(0), _ctx(1)], field, false, 5).any(is_crane), "no cranes over the trash")
	assert_true(FaunaRules.plan([_ctx(0), _ctx(1), _ctx(1)], field, false, 5).any(is_crane))


func test_plan_respects_caps_and_is_stable() -> void:
	var ctxs: Array = []
	for h: int in 60:
		ctxs.append(_ctx(5, {"hex": h, "edge": h % 2 == 0}))
	var a: Array = FaunaRules.plan(ctxs, ["city"], false, 42)
	var b: Array = FaunaRules.plan(ctxs, ["city"], false, 42)
	assert_eq(JSON.stringify(a), JSON.stringify(b), "same district, same plan")
	var per: Dictionary = {}
	var total: int = 0
	for e: Dictionary in a:
		per[e["sp"]] = int(per.get(e["sp"], 0)) + int(e["n"])
		var kind: String = str(FaunaRules.def(str(e["sp"])).get("kind", ""))
		total += 1 if kind in ["swarm", "school"] else int(e["n"])
	for sp: String in per:
		if not (str(FaunaRules.def(sp).get("kind", "")) in ["swarm", "school"]):
			assert_lte(int(per[sp]), int(FaunaRules.def(sp).get("cap", 99)), "cap for " + sp)
	assert_lte(total, int(FaunaRules.cfg().get("max_agents", 90)))
	assert_true(per.has("deer") and per.has("songbird") and per.has("cat"))
	assert_false(per.has("rat"), "no rats in a thriving district")
	# Nearest hexes win when a cap bites.
	var fd: Dictionary = {}
	for h: int in 60:
		fd[h] = float(60 - h)
	var near: Array = FaunaRules.plan(ctxs, ["city"], false, 42, fd)
	var cat_hexes: Array = near.filter(func(e: Dictionary) -> bool: return e["sp"] == "cat").map(func(e: Dictionary) -> int: return int(e["hex"]))
	for h: int in cat_hexes:
		assert_gt(h, 20, "cats placed near Lumi first")


func test_spots_keep_clear_of_junk() -> void:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	var f := HexField.new(2, 10.0, 5)
	f.generate(types, Vector2i(40, 60))
	var h: int = f.hex_count() - 1
	var pid: int = f.hex_pieces[h][0]
	var p: Vector3 = f.piece_pos[pid]
	assert_false(FaunaRules.spot_ok(f, p, 0.4, true), "never on a junk piece")
	assert_false(FaunaRules.spot_ok(f, f.hex_center(h) + Vector3(1, 0, 1), 0.3, false), "junk hex is off limits for clean-ground animals")
	for q: int in f.hex_pieces[h].duplicate():
		f.remove_piece(q)
	assert_true(f.is_clean(h))
	assert_true(FaunaRules.spot_ok(f, p, 0.05, false), "free once the pieces are gone")
	assert_false(FaunaRules.spot_ok(f, Vector3(500, 0, 500), 0.3, true), "off the field")
	var ctxs: Array = FaunaRules.contexts(f, func(hid: int) -> int: return 1 if f.is_clean(hid) else 0)
	assert_eq(ctxs.size(), f.hex_count())
	assert_true(bool(ctxs[h]["clean"]))
	assert_true(ctxs[h].has("area"), "[fauna-area] every context carries its nearby clean share")
	assert_between(float(ctxs[h]["area"]), 0.0, 1.0)


## [fauna-area] Codex audit check 10: one cleaned hex in a junked town, or the start yard alone, must not
## draw animals; each species waits for its share of the land around to be clean.
func test_animals_wait_for_the_area_around_to_be_clean() -> void:
	var city: Array = ["city"]
	var wild: Array = ["city", "wild"]
	for id: String in ["cat", "pigeon", "sparrow"]:
		var d: Dictionary = FaunaRules.def(id)
		assert_false(FaunaRules.suits(d, _ctx(1, {"area": 0.1}), city, false), id + " stays away from one clean hex in a junked town")
		assert_true(FaunaRules.suits(d, _ctx(1, {"area": 0.3}), city, false), id + " comes once 30% around is clean")
	var rabbit: Dictionary = FaunaRules.def("rabbit")
	assert_false(FaunaRules.suits(rabbit, _ctx(3, {"area": 0.4}), wild, false))
	assert_true(FaunaRules.suits(rabbit, _ctx(3, {"area": 0.5}), wild, false), "rabbits at 50%")
	for id: String in ["deer", "fox"]:
		var d: Dictionary = FaunaRules.def(id)
		assert_false(FaunaRules.suits(d, _ctx(4, {"edge": true, "area": 0.6}), wild, false), id + " waits for 70%")
		assert_true(FaunaRules.suits(d, _ctx(4, {"edge": true, "area": 0.7}), wild, false))
	assert_true(FaunaRules.suits(FaunaRules.def("rat"), _ctx(0, {"removed": 0.1, "area": 0.0}), city, false), "rats don't care")
	for d: Dictionary in FaunaRules.defs():
		var w: String = str(d.get("where", "land"))
		if (w == "land" or w == "shore") and not bool(d.get("junk", false)):
			assert_true(d.has("min_area"), "%s needs a min_area in data/fauna.json" % d["id"])


func test_base_yard_gets_no_free_level() -> void:
	var city: Array = ["city"]
	var yard: Dictionary = _ctx(-1, {"hub": true, "clean": true, "near_level": -1, "area": 0.0})
	for id: String in ["cat", "pigeon", "sparrow"]:
		assert_false(FaunaRules.suits(FaunaRules.def(id), yard, city, false), id + " doesn't come to the start yard before any cleaning")
	yard["near_level"] = 1
	assert_false(FaunaRules.suits(FaunaRules.def("cat"), yard, city, false), "one clean hex beside the yard is not enough")
	yard["area"] = 0.35
	assert_true(FaunaRules.suits(FaunaRules.def("cat"), yard, city, false), "cats visit the yard once the streets around are cleaning up")


func test_area_share_counts_clean_land_but_not_yards_or_water() -> void:
	# A strip 0-1-2-3-4: 0 is a base yard, 4 is water, 1 is clean, 2-3 still junked.
	var nb: Callable = func(c: int) -> Array: return [c - 1, c + 1] if c > 0 and c < 4 else ([1] if c == 0 else [3])
	var counted: Callable = func(c: int) -> bool: return c != 0 and c != 4
	var clean: Callable = func(c: int) -> bool: return c == 1
	assert_almost_eq(FaunaRules.area_share(0, nb, counted, clean), 0.0, 0.001, "a single clean tile beside a yard is too small")
	assert_almost_eq(FaunaRules.area_share(3, nb, counted, clean), 0.0, 0.001, "a dirty tile cannot borrow nearby habitat")
	assert_almost_eq(FaunaRules.area_share(4, nb, func(c: int) -> bool: return false, clean), 0.0, 0.001, "nothing counted -> 0")


func test_every_model_builds_with_a_rig() -> void:
	for id: String in ["cat", "cat_sit", "cat_curl", "rabbit", "deer", "deer_stag", "fox", "fennec", "arctic_fox", "lizard", "frog",
			"seal", "turtle", "fish", "bee", "pigeon", "pigeon_fly", "sparrow", "songbird", "songbird_fly", "gull_fly", "duck", "heron", "crane_fly"]:
		var m: Mesh = FaunaModels.mesh(id)
		assert_not_null(m, id)
		assert_true(Fauna.is_rigged(m), id + " carries CUSTOM0")
		var tris: int = (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		assert_between(tris, 20, 12000, id + " triangle budget")
	var rat: Mesh = FaunaModels.mesh("rat")
	assert_not_null(rat)
	var bb: AABB = rat.get_aabb()
	gut.p("rat mesh aabb %s rigged=%s" % [str(bb), str(Fauna.is_rigged(rat))])
	assert_gt(maxf(bb.size.x, bb.size.z), 0.05)


func test_custom_data_packs_head_and_coat() -> void:
	var c: Color = Fauna.pack_custom(1.0, 0.5, 0.6, 0.9, 3, 0.4)
	var yaw: float = floor(c.b) / 50.0 - 2.0
	var pitch: float = fposmod(c.b, 1.0) / 0.99 * 2.5 - 1.0
	assert_almost_eq(yaw, 0.6, 0.03)
	assert_almost_eq(pitch, 0.9, 0.02)
	assert_eq(int(floor(c.a / 2.0)), 3)
	assert_almost_eq(fposmod(c.a, 2.0), 0.4, 0.001)


func test_sightings_and_queued_notices_wait_for_the_whole_opening() -> void:
	var w := FakeWorld.new()
	add_child_autofree(w)
	w.intro = Intro.new()
	w.add_child(w.intro)
	var fa := Fauna.new()
	fa.world = w
	w.add_child(fa)
	fa.set_process(false)
	fa._toast_q.append("test sighting")
	watch_signals(EventBus)
	for phase: String in ["_waiting", "running", "ending"]:
		w.intro.set(phase, true)
		fa._sightings_tick(1.0)
		assert_lte(fa._sight_t, 0.0, "no scans using the film camera")
		assert_eq(fa._toast_q.size(), 1, "keep the notice through " + phase)
		assert_signal_not_emitted(EventBus, "toast")
		w.intro.set(phase, false)
	fa._sightings_tick(0.05)
	fa._sightings_tick(0.05)
	assert_true(fa._toast_q.is_empty())
	assert_signal_emit_count(EventBus, "toast", 1)


func test_sightings_photos_and_adoption_persist_in_flags() -> void:
	GameState.flags.erase("fauna_seen")
	GameState.flags.erase("fauna_photos")
	GameState.flags.erase("fauna_cat")
	var w := FakeWorld.new()
	w.field = HexField.new(1, 10.0, 3)
	add_child_autofree(w)
	var fa := Fauna.new()
	fa.world = w
	w.add_child(fa)
	fa.set_process(false)
	assert_true(fa.mark_seen("deer"))
	assert_false(fa.mark_seen("deer"), "once")
	assert_true(bool(GameState.flags.get("seen_deer", false)))
	assert_true(Codex.is_unlocked("animals:deer"))
	fa.record_photo("fish")
	assert_true("fish" in GameState.flags["fauna_photos"])
	assert_true(Collection.has("pic_fish"))
	assert_true(bool(GameState.flags.get("seen_fish", false)))
	var cat := Fauna.Animal.new()
	cat.sp = "cat"
	cat.kind = "cat"
	cat.key = "cat|3|0"
	cat.coat = 2
	fa.adopt(cat)
	var info: Dictionary = fa.adopted_cat()
	assert_true(str(info.get("name", "")) in Fauna.CAT_NAMES)
	assert_eq(int(info["coat"]), 2)
	assert_eq(int(info["hub"]), 0)
	assert_true(cat.named)
	# Round trip through the save format.
	var back: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_eq(str(back["fauna_cat"]["name"]), str(info["name"]))


func test_a_small_patch_by_the_water_is_not_a_whole_habitat() -> void:
	var g := SphereGrid.new()
	g.generate(3)
	var nb := func(c: int) -> Array: return Array(g.neighbors(c))
	var h := 300
	var window := {h: true}
	for ring: int in 2:
		for c: int in window.keys():
			for j: int in g.neighbors(c):
				window[j] = true
	var up: Vector3 = g.centers[h].normalized()
	var side: Vector3 = up.cross(Vector3.RIGHT).normalized()
	var land := func(c: int) -> bool: return g.centers[c].normalized().dot(side) > -0.02  # water on one side
	var near := func(c: int) -> bool: return window.has(c)
	assert_lt(FaunaRules.area_share(h, nb, land, near), 0.7, "only the shore patch is clean: too small for a deer")
	assert_almost_eq(FaunaRules.area_share(h, nb, land, func(_c: int) -> bool: return true), 1.0, 0.001, "the whole shore is clean: a habitat")


func test_restoration_requires_connected_land_and_excludes_water_and_yards() -> void:
	# Centre, six immediate neighbours, six outer tiles. The sixth spoke
	# ends in water and the fifth ends in a yard.
	var nb := func(c: int) -> Array:
		if c == 0:
			return [1, 2, 3, 4, 5, 6]
		return [0, c + 6] if c <= 6 else [c - 6]
	var counted := func(c: int) -> bool: return c < 11
	var scattered := func(c: int) -> bool: return c not in [2, 3, 4]
	assert_eq(FaunaRules.area_share(0, nb, counted, scattered), 0.0, "seven scattered tiles are not a habitat")
	assert_almost_eq(FaunaRules.area_share(0, nb, counted, func(c: int) -> bool: return c < 7), 7.0 / 19.0, 0.001, "the window is short of land: the patch still counts by its own size")
	assert_eq(FaunaRules.area_share(0, nb, func(c: int) -> bool: return c > 0, func(_c: int) -> bool: return true), 0.0, "yard cannot join separate patches")

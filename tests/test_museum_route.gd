extends GutTest
## Every planet has a hall for its own finds, the last one a hall for all of them.
## Give it a real site manager and a tilted yard without generating a planet.

class YardOrbit extends SliceOrbit:
	var site: Node3D

	func yard_slot(_anchor: String, flat_pos: Vector3) -> Array:
		return [site, Transform3D(Basis(), flat_pos)]


class YardWorld extends Node3D:
	var orbit: SliceOrbit
	var field: HexField
	var interactables: Interactables
	var patch: Node3D


var _flags: Dictionary
var _stats: Dictionary
var _orbit: Dictionary
var _world: Dictionary
var _districts: Dictionary
var _currencies: Dictionary
var _profile: Dictionary
var _persist: bool
var _dev: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_orbit = GameState.orbit
	_world = GameState.world
	_districts = GameState.districts
	_currencies = GameState.currencies
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	_dev = DevHooks.args.duplicate(true)
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {"schema": 1}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.currencies = {}
	for id: String in Museum.cost():
		GameState.currencies[id] = BigNum.from_float(2.0 * float(Museum.cost()[id]))
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	DevHooks.args["open-planets"] = true


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.orbit = _orbit
	GameState.world = _world
	GameState.districts = _districts
	GameState.currencies = _currencies
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	DevHooks.args.clear()
	DevHooks.args.merge(_dev)


func _been_to_ochre() -> void:
	CradleMode.worlds().append({"index": 1, "planet": "ochre"})


func _yard() -> YardWorld:
	var yard := YardWorld.new()
	add_child_autofree(yard)
	yard.patch = Node3D.new()
	yard.add_child(yard.patch)
	var orbit := YardOrbit.new()
	autofree(orbit)
	yard.orbit = orbit
	orbit.sites = OrbitSites.new()
	orbit.add_child(orbit.sites)
	orbit.sites.sm = SiteManager.new()
	orbit.sites.add_child(orbit.sites.sm)
	orbit.sites.sm.nearest = 0
	orbit.site = Node3D.new()
	yard.add_child(orbit.site)
	orbit.site.transform = Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(500, 0, 0))
	return yard


func test_nothing_offers_the_hall_before_the_next_planet() -> void:
	Homeward.state()["pct"]["verdance"] = 1.0
	for e: Dictionary in HubPlan.entries("verdance"):
		HubPlan.state(int(e["site"]))["woken"] = true
	var yard := _yard()
	assert_false(HubBuilds.listed(yard, "museum"))
	assert_null(Museum.attach(yard))
	var panel := CodexScreen.new()
	add_child_autofree(panel)
	panel._build_collection()
	assert_eq(panel._c_reward.text, "", "the Codex keeps it to itself")
	_been_to_ochre()
	assert_true(HubBuilds.listed(yard, "museum"))
	panel._show_exhibit(Museum.exhibit("duck"))
	assert_ne(panel._c_reward.text, "")


func test_single_tilted_hall_displays_late_finds_and_survives_a_reload() -> void:
	_been_to_ochre()
	var yard := _yard()
	yard.orbit.sites.sm.nearest = 1
	assert_null(Museum.attach(yard))
	yard.orbit.sites.sm.nearest = 0
	assert_true(HubBuilds.listed(yard, "museum"))
	assert_true(HubBuilds.build(yard, "museum"))
	assert_false(HubBuilds.listed(yard, "museum"))
	assert_false(HubBuilds.build(yard, "museum"))
	var hall := yard.get_node("Museum") as Museum
	assert_same(Museum.attach(yard), hall)
	assert_gt(hall.global_basis.y.dot((yard.orbit as YardOrbit).site.global_basis.y), 0.999)
	assert_false(hall.build_from_hub())
	assert_almost_eq(GameState.get_currency("parts").to_float(), float(Museum.cost()["parts"]), 0.001)
	assert_eq(hall.plinths.size(), Museum.shown("verdance").size())
	yard.patch.global_position = hall.to_global(Vector3(0, 1, -6))
	hall._process(0.1)
	assert_false(hall._roof.visible)
	yard.patch.global_position = hall.to_global(Vector3(0, 1, 6))
	hall._process(0.1)
	assert_true(hall._roof.visible)
	assert_eq(hall.plinths["tin_rocket"].get_node("Top").get_child_count(), 0)
	var neighbour := hall.plinths["seed_tin"] as Node3D
	assert_true(Treasures.keep("tin_rocket"))
	hall._refresh_exhibits()
	assert_not_null(hall.plinths["tin_rocket"].find_child("Treasure_tin_rocket", true, false))
	assert_same(hall.plinths["seed_tin"], neighbour)
	assert_eq(hall._count.text, tr("%d / %d complete") % [1, Museum.shown("verdance").size()])
	var reloaded := Museum.attach(_yard())
	reloaded.fill_all()
	assert_not_null(reloaded.plinths["tin_rocket"].find_child("Treasure_tin_rocket", true, false))
	assert_eq(int(GameState.stats["museum_built"]), 1)


func test_codex_shows_kept_notes_local_clues_and_no_unvisited_spoilers() -> void:
	Treasures.keep("tin_rocket")
	var panel := CodexScreen.new()
	add_child_autofree(panel)
	var card := panel._build_collection()
	assert_eq(card.get_meta("exhibit")["id"], "tin_rocket")
	assert_eq(panel._c_text.text, tr(str(Treasures.def("tin_rocket")["note"])))
	panel._show_exhibit(Museum.exhibit("seed_tin"))
	assert_true(panel._c_text.text.contains(tr(str(Treasures.def("seed_tin")["hint"]))))
	panel._show_exhibit(Museum.exhibit("lunch_tin"))
	assert_eq(panel._c_where.text, "? ? ?")


func test_profile_preserves_finds_without_copying_hall_puzzles_or_spots() -> void:
	GameState.flags = {"treasures": ["tin_rocket"], "treasure_spots": {"tin_rocket": 11},
		"museum_built": true, "eggs_found": ["duck"], "egg_duck": true, "egg_gnomes_parts": [1, 2]}
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	GameState.flags = {"treasures": ["lunch_tin"], "treasure_spots": {"lunch_tin": 76}}
	CradleMode.restore_locker()
	CradleMode.restore_locker()
	assert_eq(GameState.flags["treasures"].size(), 2)
	assert_eq(GameState.stats["treasures_found"], 2)
	assert_false(Treasures.keep("tin_rocket"))
	assert_true(Codex.kept_curiosity("duck"))
	assert_false(EasterEggs.is_found("duck"))
	assert_eq(EggCollect.count("gnomes"), 0)
	assert_eq(Museum.progress(Museum.exhibit("gnomes")), Vector2i(2, 5))
	assert_eq(GameState.flags["treasure_spots"], {"lunch_tin": 76})
	assert_true(GameState.flags["museum_established"])
	assert_false(Museum.built())


func test_each_keepsake_counts_and_completion_happens_once() -> void:
	GameState.flags["museum_built"] = true
	GameState.flags["egg_gnomes_parts"] = [0, 1, 2, 3, 4]
	GameState.flags["museum_eggs"] = Codex.egg_defs().map(func(e: Dictionary): return e["id"])
	GameState.flags["trinkets"] = Collection.defs().map(func(d: Dictionary): return d["id"])
	GameState.flags["shards_found"] = Economy.read_json("res://data/shards.json")["shards"].map(func(d: Dictionary): return d["id"])
	GameState.flags["visions_found"] = Museum.vision_ids()
	for d: Dictionary in Museum.FieldRelics.catalog():
		Codex.unlock("relics:" + str(d["id"]))
	for id: String in Tunes.listed():
		if not Tunes.is_found(id):
			(Tunes.st()["found"] as Array).append(id)
	for x: Dictionary in Museum.exhibits():
		if x["kind"] == "relic":
			Homeward.relics().append(x["ref"])
	for planet: String in Treasures.planets():
		for d: Dictionary in Treasures.list(planet) + Treasures.others(planet):  # what the crew turns up is not in the Museum
			var id := str(d["id"])
			assert_eq(Museum.exhibit(id)["planet"], planet)
			if id != "harmonica":
				Treasures.keep(id)
	assert_eq(Museum.filled(), Museum.exhibits().size() - 1)
	assert_false(Museum.check_complete())
	Treasures.keep("harmonica")
	assert_false(Museum.check_complete(), "Verdance's hall shows only its own")
	DevHooks.args["museum-planet"] = "anvil"
	assert_true(Museum.check_complete())
	assert_false(Museum.check_complete())


func test_each_frontier_curiosity_has_a_real_globe_base() -> void:
	for e: Dictionary in Codex.egg_defs():
		if e.get("where") != "frontier":
			continue
		var biome := str(e["biome"])
		var loc: Dictionary = EggPropsLate.frontier_sites()[biome]
		var planet := str(loc["planet"])
		var site := int(loc["site"])
		assert_ne(HubPlan.hub_name(planet, site), "")
		assert_eq(EggPropsLate.globe_frontier(planet, site), biome)
		assert_eq(EggPropsLate.globe_frontier(planet, 0), "")
		if planet == "verdance":
			assert_true(Codex.egg_where(e).contains(HubPlan.hub_name(planet, site)))
		else:
			assert_false(Codex.egg_where(e).contains(Homeward.planet_name(Homeward.planet_index(planet))))


func test_constellation_uses_the_yards_local_sky() -> void:
	var yard := _yard()
	var frame := (yard.orbit as YardOrbit).site
	var eggs := EasterEggs.new()
	frame.add_child(eggs)
	eggs._build_stars()
	var stars := eggs.get_node("WrenConstellation") as Node3D
	assert_gt(stars.global_basis.z.dot((frame.global_position - stars.global_position).normalized()), 0.999)
	assert_gt((eggs.star_center() - frame.global_position).dot(frame.global_basis.y), 200.0)


func test_large_sets_give_every_pickup_a_marker() -> void:
	var m := Museum.new()
	add_child_autofree(m)
	var x := Museum.exhibit("shards")
	var total := Museum.progress(x).y
	var tray := m._piece(x, Vector2i(total, total))
	assert_eq(tray.get_child_count(), total + 1, "one tray and one marker per find")
	tray.free()
	for id: String in ["trinkets", "curiosities", "cds"]:  # these have a case or a wall with a place for each
		var each := Museum.exhibit(id)
		assert_eq(Museum.case_slots(str(each["kind"]), MuseumHall.WIDTH, 13.3).size(), Museum.progress(each).y)


func test_every_curiosity_is_in_the_campaign_plan() -> void:
	var eggs := EasterEggs.new()
	autofree(eggs)
	var data := Economy.read_json("res://data/eggs.json")
	for e: Dictionary in data["eggs"]:
		eggs.order.append(str(e["id"]))
		eggs.defs[e["id"]] = e
	var places := {}
	for k: int in Homeward.planets().size():
		var p := Homeward.planet_def(k)
		if k > 0:
			Homeward.make_planet_world(k)
			CradleMode.profile["current"] = k
		for town: Dictionary in HubPlan.entries(str(p["id"])):
			eggs.hub_index = int(town["site"])
			for id: String in eggs.globe_eggs(data, str(p["id"]), int(p["seed"])):
				places[id] = true
	for id: String in eggs.order:
		assert_has(places, id, "a route to %s exists on at least one planet" % id)

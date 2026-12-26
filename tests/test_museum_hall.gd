extends GutTest
## The Museum's hall as Lumi finds it: a place for every collectible, old and new saves, and the way
## the player hears about it after Verdance's ending.

class Yard extends Node3D:
	var interactables: Interactables
	var patch: Node3D


class LoudGuide extends MuseumGuide:
	var at_home: bool = true

	func quiet() -> bool:
		return true

	func home() -> bool:
		return at_home


var _kept: Array
var _dev: Dictionary
var _profile: Dictionary


func before_each() -> void:
	_kept = [GameState.flags, GameState.stats, GameState.orbit, GameState.currencies]
	_dev = DevHooks.args.duplicate(true)
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {"schema": 1}
	GameState.currencies = {}
	DevHooks.args["open-planets"] = true
	DevHooks.args["museum-planet"] = "anvil"  # the whole hall; the tests of one planet's own say so
	_profile = CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()


func after_each() -> void:
	GameState.flags = _kept[0]
	GameState.stats = _kept[1]
	GameState.orbit = _kept[2]
	GameState.currencies = _kept[3]
	DevHooks.args.clear()
	DevHooks.args.merge(_dev)
	MuseumGuide.offer = false
	CradleMode.profile = _profile


## A planet Lumi has been to besides Verdance.
func _been_to(planet: String) -> void:
	CradleMode.worlds().append({"index": CradleMode.worlds().size(), "planet": planet})


func _hall() -> Museum:
	var m := Museum.new()
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.interactables = Interactables.new()
	autofree(yard.interactables)
	yard.patch = Node3D.new()
	yard.add_child(yard.patch)
	m.world = yard
	yard.add_child(m)
	m._build_hall(false)
	return m


func _find_everything() -> void:
	GameState.flags["museum_built"] = true
	GameState.flags["egg_gnomes_parts"] = [0, 1, 2, 3, 4]
	GameState.flags["museum_eggs"] = Codex.egg_defs().map(func(e: Dictionary) -> String: return str(e["id"]))
	GameState.flags["trinkets"] = Collection.defs().map(func(d: Dictionary) -> String: return str(d["id"]))
	GameState.flags["shards_found"] = (Economy.read_json("res://data/shards.json")["shards"] as Array).map(func(d: Dictionary) -> String: return str(d["id"]))
	GameState.flags["visions_found"] = Museum.vision_ids()
	for id: String in Tunes.listed():
		if not Tunes.is_found(id):
			(Tunes.st()["found"] as Array).append(id)
	for d: Dictionary in Museum.FieldRelics.catalog():
		Codex.unlock("relics:" + str(d["id"]))
	for planet: String in Treasures.planets():
		for d: Dictionary in Treasures.all(planet):
			Treasures.keep(str(d["id"]))
	for x: Dictionary in Museum.exhibits():
		if str(x["kind"]) == "relic":
			Homeward.relics().append(str(x["ref"]))


func test_every_find_has_a_place_of_its_own() -> void:
	var on_plinths: Array = []
	for r: Array in Museum.rows():
		assert_lte(r.size(), 8, "a row keeps the aisle and the walk along the cases free")
		on_plinths.append_array(r)
	var want: Array = []
	for x: Dictionary in Museum.exhibits():
		if not str(x["kind"]) in Museum.CASES:
			want.append(str(x["id"]))
	on_plinths.sort()
	want.sort()
	assert_eq(on_plinths, want)
	var d: float = MuseumHall.depth(Museum.rows().size())
	for p: Array in [["eggs", Codex.curiosities_total()], ["trinkets", Collection.total()], ["cds", Tunes.listed().size()]]:
		var slots: Array = Museum.case_slots(p[0], MuseumHall.WIDTH, d)
		assert_eq(slots.size(), p[1], "%s: a place for each" % p[0])
		for i: int in slots.size():
			var at: Vector3 = (slots[i]["at"] as Transform3D).origin
			assert_true(absf(at.x) < MuseumHall.WIDTH * 0.5 and at.z > -d and at.z < 0.0 and at.y < MuseumHall.WALL_H, "%s hangs inside the hall" % slots[i]["id"])
			for k: int in i:
				assert_gt(at.distance_to((slots[k]["at"] as Transform3D).origin), 0.25, "%s and %s don't share a spot" % [slots[i]["id"], slots[k]["id"]])


func test_every_trinket_has_its_own_model() -> void:
	for t: Dictionary in Collection.defs():
		var id: String = str(t["id"])
		if MuseumSmall.is_photo(id):
			var animal: String = id.trim_prefix("pic_")
			assert_true(MuseumSmall.VISITORS.has(id.trim_prefix("photo_")) or FaunaModels.has(animal) or FaunaModels.has(animal + "_fly"), "%s shows a real animal" % id)
		else:
			assert_has(MuseumSmall.SHAPES, id)


func test_full_hall_sets_everything_out_a_little_at_a_time() -> void:
	_find_everything()
	var m := _hall()
	assert_eq(Museum.filled(), Museum.exhibits().size())
	assert_gt(m._jobs.size(), 30, "the finds wait for quiet frames")
	assert_null(m.plinths["duck"].get_node("Top").get_child(0) if m.plinths["duck"].get_node("Top").get_child_count() > 0 else null)
	m.fill_all()
	for id: String in m.plinths:
		var top: Node = m.plinths[id].get_node_or_null("Top")
		if top:
			assert_eq(top.get_child_count(), 1, "%s stands on its plinth" % id)
	for id: String in m._bays:
		for bay: Dictionary in m._bays[id]:
			assert_gt((bay["node"] as MeshInstance3D).mesh.get_surface_count(), 0, "%s: a filled bay" % id)
	assert_true(GameState.flags.get("museum_complete", false))


func test_a_new_find_redoes_only_its_own_bay() -> void:
	GameState.flags["museum_built"] = true
	var m := _hall()
	m.fill_all()
	var bays: Array = m._bays["trinkets"]
	var before: Array = bays.map(func(b: Dictionary) -> Mesh: return (b["node"] as MeshInstance3D).mesh)
	Collection.grant(str(bays[1]["slots"][0]["id"]), true)
	m._refresh_exhibits()
	assert_eq(m._jobs.size(), 2, "its model, then its bay")
	m.fill_all()
	for i: int in bays.size():
		var now: Mesh = (bays[i]["node"] as MeshInstance3D).mesh
		assert_eq(now == before[i], i != 1)


func test_old_saves_keep_their_hall_and_their_finish() -> void:
	# A save from before the CDs, visions and ferry finds counted.
	GameState.flags = {"museum_built": true, "museum_complete": true, "egg_duck": true, "treasures": ["tin_rocket"]}
	DevHooks.args["museum-planet"] = "verdance"
	assert_true(Museum.unlocked())
	assert_true(Museum.built())
	var m := _hall()
	m.fill_all()
	assert_true(GameState.flags["museum_complete"], "nothing takes a finish away")
	assert_eq(m.plinths["duck"].get_node("Top").get_child_count(), 1)
	assert_not_null(m.plinths["tin_rocket"].find_child("Treasure_tin_rocket", true, false))
	assert_false(Museum.check_complete(), "and it is not handed out twice")


func test_e_reads_the_exhibit_in_front_of_lumi() -> void:
	GameState.flags["museum_built"] = true
	var m := _hall()
	for id: String in ["duck", "tin_rocket", "mitten"]:
		assert_eq(m.nearest_exhibit((m.plinths[id] as Node3D).position + Vector3(0, 0, 0.9)), id)
	var c: Vector3 = MuseumHall.case_span(m._w, m._depth, -1.0)
	assert_eq(m.nearest_exhibit(Vector3(c.x + 0.4, 0, c.z + 0.2)), "curiosities")
	assert_eq(m.nearest_exhibit(Vector3(0, 0, 1.5)), "", "the doorway belongs to nothing")
	(m.world as Yard).patch.position = (m.plinths["duck"] as Node3D).position + Vector3(0, 0, 0.9)
	m._process(0.2)
	assert_eq(m._focus_id, "duck")
	assert_eq((m.world as Yard).interactables.prompt((m.world as Yard).patch.global_position), tr("E   read the plaque"))


func test_each_planet_has_a_hall_of_its_own_finds() -> void:
	for k: int in Homeward.planets().size() - 1:
		var id: String = str(Homeward.planet_def(k)["id"])
		DevHooks.args["museum-planet"] = id
		assert_false(Museum.whole())
		var on_plinths: Array = []
		for r: Array in Museum.rows():
			assert_lte(r.size(), 8 if k == 0 else 4)
			on_plinths.append_array(r)
		for x: Dictionary in Museum.shown():
			assert_true(str(x["planet"]) == id or str(x.get("scope", "")) == id, "%s belongs to %s" % [x["id"], id])
			assert_ne(str(x["kind"]), "trinkets", "trinkets belong to no planet: only the last hall has them")
			assert_eq(str(x["id"]) in on_plinths, not Museum.in_case(x, id))
			assert_true(Museum.hint(x) != "", "%s has a hint" % x["id"])
			if Museum.in_case(x, id):
				var size: Vector2 = Museum.size()
				var slots: Array = Museum.case_slots(str(x["kind"]), size.x, size.y, id)
				assert_eq(slots.size(), Museum.progress(x).y, "%s %s: a place for each" % [id, x["id"]])
				for i: int in slots.size():
					var at: Vector3 = (slots[i]["at"] as Transform3D).origin
					assert_true(absf(at.x) < size.x * 0.5 and at.z > -size.y and at.z < 0.0 and at.y < MuseumHall.WALL_H)
					for j: int in i:
						assert_gt(at.distance_to((slots[j]["at"] as Transform3D).origin), 0.25)
		GameState.flags["museum_built"] = true
		var m := _hall()
		m.fill_all()
		assert_eq(m.plinths.size(), Museum.shown().size(), "%s sets out only its own" % id)


func test_every_curiosity_and_cd_belongs_to_one_planet() -> void:
	var eggs: Array = []
	var discs: Array = []
	for k: int in Homeward.planets().size():
		eggs.append_array(Museum.egg_ids(str(Homeward.planet_def(k)["id"])))
		discs.append_array(Museum.cd_ids(str(Homeward.planet_def(k)["id"])))
	for id: String in eggs:
		assert_eq(eggs.count(id), 1, id)
	assert_eq(discs.size(), Tunes.listed().size())
	# The two that only grow in the last planet's new world stand in the whole hall alone.
	assert_eq(eggs.size(), Codex.curiosities_total() - 2)


func test_a_planet_has_a_finish_of_its_own() -> void:
	_find_everything()
	assert_false(Museum.check_planet(), "the whole hall has the big one")
	assert_true(Museum.check_complete())
	for id: String in ["verdance", "ochre", "tidewell", "rime"]:
		DevHooks.args["museum-planet"] = id
		GameState.flags.erase("museum_complete")
		assert_false(Museum.check_complete(), "only the last planet's hall completes the collection")
		assert_true(Museum.check_planet(), id)
		assert_false(Museum.check_planet(), "once")
	assert_eq(Museum.tally("verdance").x, Museum.tally("verdance").y)


func test_a_planets_museum_waits_for_the_next_planet() -> void:
	DevHooks.args["museum-planet"] = "verdance"
	assert_false(Museum.unlocked())
	assert_ne(Museum.blocker(), "")
	GameState.flags[VerdanceEnding.STEP] = VerdanceEnding.STEPS[-1]
	Homeward.state()["answered"] = true
	assert_false(Museum.unlocked(), "Verdance's own ending is not enough")
	assert_false(MuseumGuide.due())
	assert_eq(MuseumGuide.note_for(), "")
	_been_to("ochre")
	assert_true(Museum.unlocked())
	assert_true(MuseumGuide.due())
	DevHooks.args["museum-planet"] = "ochre"
	assert_false(Museum.unlocked(), "Ochre's waits for Tidewell")
	assert_eq(MuseumGuide.note_for(), "verdance", "Ochre brings the news")
	GameState.flags["museum_established"] = true
	assert_eq(MuseumGuide.note_for(), "", "not to a save that built it long ago")
	_been_to("tidewell")
	assert_true(Museum.unlocked())
	DevHooks.args["museum-planet"] = "anvil"
	assert_true(Museum.unlocked(), "the last one is there on arrival")
	assert_false(MuseumGuide.due(), "but nobody speaks of it before Lumi can pay")
	for id: String in Museum.cost():
		GameState.currencies[id] = BigNum.from_float(1e8)
	assert_true(MuseumGuide.due())
	GameState.flags["museum_built"] = true
	assert_false(MuseumGuide.due(), "nothing to say once it stands")


func test_the_card_never_takes_the_money_for_the_way_on() -> void:
	DevHooks.args["museum-planet"] = "verdance"
	for id: String in Museum.cost():
		assert_has(["cubes", "parts"], id)
		GameState.currencies[id] = BigNum.from_float(float(Museum.cost()[id]))
	assert_true(GameState.can_afford_all(Museum.cost()))
	assert_false(MuseumGuide.affordable(), "the next drive comes first")
	for id: String in Museum.cost():
		GameState.currencies[id] = BigNum.from_float(float(Museum.cost()[id]) + float(Homeward.next_drive()["cost"][id]))
	assert_true(MuseumGuide.affordable())


## Cleaning along the yard's edge changed the goal card 30 times in 12 minutes (second Mac, 25 Dec 2026).
func test_the_card_does_not_change_with_every_step_over_the_yards_edge() -> void:
	DevHooks.args["museum-planet"] = "verdance"
	GameState.flags[MuseumGuide.TOLD] = true
	GameState.flags[VerdanceEnding.STEP] = VerdanceEnding.STEPS[-1]
	Homeward.state()["answered"] = true
	_been_to("ochre")
	var g: LoudGuide = autofree(LoudGuide.new())
	_pay_for_all()
	assert_true(MuseumGuide.due())
	g.at_home = false
	g.tick(1.0)
	assert_false(MuseumGuide.offer, "never first offered away from home")
	for i: int in 60:
		g.at_home = i % 20 < 5  # in for 5 s, out for 15
		g.tick(1.0)
		assert_true(MuseumGuide.offer, "second %d" % i)
	assert_almost_eq(float(GameState.flags[MuseumGuide.SHOWN]), 60.0, 0.01, "every second counts once")
	g.at_home = false
	for i: int in int(MuseumGuide.STAY_S):
		g.tick(1.0)
	assert_false(MuseumGuide.offer, "gone for good after a while away")
	g.at_home = true
	g.tick(1.0)
	assert_true(MuseumGuide.offer)
	GameState.flags["museum_built"] = true
	g.tick(1.0)
	assert_false(MuseumGuide.offer, "at once when it stands")


func _pay_for_all() -> void:
	for id: String in Museum.cost():
		GameState.currencies[id] = BigNum.from_float(1.0e12)
	for id: String in Homeward.next_drive().get("cost", {}):
		GameState.currencies[id] = BigNum.from_float(1.0e12)


func test_lines_and_card_fit() -> void:
	for l: String in MuseumGuide.LINES + MuseumGuide.LAST_LINES:
		assert_lte(l.length(), 60)
	assert_lt(MuseumGuide.WHY.length(), 60)
	assert_lt(MuseumGuide.LAST_WHY.length(), 60)
	var s: Dictionary = MuseumGuide.step()
	assert_true(s.has("_ending"), "the card never completes a goal of the story by itself")
	assert_eq(s["_yard_price"], Museum.cost())


func test_every_museum_has_a_place_at_its_base() -> void:
	for k: int in Homeward.planets().size():
		var id: String = str(Homeward.planet_def(k)["id"])
		assert_gt(float(Museum.setting("cost", {}, id)["cubes"]), 0.0)
		assert_true((Museum.cfg()["planets"][id] as Dictionary).has("pos"), "%s says where its Museum stands" % id)
		var g: Rect2 = Museum.ground(id)
		assert_lt(maxf(g.position.length(), g.end.length()), 48.0, "%s: at the home base" % id)
		assert_false(g.has_point(Vector2.ZERO))
		for r: Array in (Museum.cfg()["planets"][id] as Dictionary).get("rows", []):
			for x: String in r:
				assert_true(Museum.shown(id).any(func(e: Dictionary) -> bool: return str(e["id"]) == x), "%s: %s is one of its exhibits" % [id, x])


## Anvil's bases take their heading from the map's seed. The home base must not: its machines, pad and
## Museum are placed for one heading, and a new map once turned the Foundry into the hall.
func test_anvils_home_base_faces_the_same_way_on_every_map() -> void:
	for seed_v: int in [4471, 88019, 7]:
		var home: Node3D = autofree(Node3D.new())
		AnvilSites._vary(home, "foundry_yard", {"seed": seed_v, "hub_index": 0})
		assert_eq(home.rotation.y, AnvilSites.HOME_YAW, "seed %d" % seed_v)
	var other: Node3D = autofree(Node3D.new())
	AnvilSites._vary(other, "foundry_yard", {"seed": 88019, "hub_index": 3})
	assert_ne(other.rotation.y, AnvilSites.HOME_YAW, "the other bases keep their own")

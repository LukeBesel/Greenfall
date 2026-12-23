extends GutTest
## The Museum's hall as Lumi finds it: a place for every collectible, old and new saves, and the way
## the player hears about it after Verdance's ending.

class Yard extends Node3D:
	var interactables: Interactables
	var patch: Node3D


class LoudGuide extends MuseumGuide:
	func quiet() -> bool:
		return true


var _kept: Array
var _dev: Dictionary


func before_each() -> void:
	_kept = [GameState.flags, GameState.stats, GameState.orbit, GameState.currencies]
	_dev = DevHooks.args.duplicate(true)
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {"schema": 1}
	GameState.currencies = {}
	DevHooks.args["open-planets"] = true


func after_each() -> void:
	GameState.flags = _kept[0]
	GameState.stats = _kept[1]
	GameState.orbit = _kept[2]
	GameState.currencies = _kept[3]
	DevHooks.args.clear()
	DevHooks.args.merge(_dev)
	MuseumGuide.offer = false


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
	GameState.flags["visions_found"] = VisionTvs.visions().map(func(d: Dictionary) -> String: return str(d["id"]))
	for id: String in Tunes.listed():
		if not Tunes.is_found(id):
			(Tunes.st()["found"] as Array).append(id)
	for d: Dictionary in Museum.FieldRelics.catalog():
		Codex.unlock("relics:" + str(d["id"]))
	for planet: String in Treasures.planets():
		for d: Dictionary in Treasures.list(planet):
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
		var slots: Array = Museum.case_slots(p[0], d)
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
			assert_true(MuseumSmall.VISITORS.has(id.trim_prefix("photo_")) or animal in FaunaModels.IDS or animal + "_fly" in FaunaModels.IDS, "%s shows a real animal" % id)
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
	assert_eq(m._jobs.size(), 1)
	m.fill_all()
	for i: int in bays.size():
		var now: Mesh = (bays[i]["node"] as MeshInstance3D).mesh
		assert_eq(now == before[i], i != 1)


func test_old_saves_keep_their_hall_and_their_finish() -> void:
	# A save from before the CDs, visions and ferry finds counted.
	GameState.flags = {"museum_built": true, "museum_complete": true, "egg_duck": true, "treasures": ["tin_rocket"]}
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
	var c: Vector3 = MuseumHall.case_span(m._depth, -1.0)
	assert_eq(m.nearest_exhibit(Vector3(c.x + 0.4, 0, c.z + 0.2)), "curiosities")
	assert_eq(m.nearest_exhibit(Vector3(0, 0, 1.5)), "", "the doorway belongs to nothing")
	(m.world as Yard).patch.position = (m.plinths["duck"] as Node3D).position + Vector3(0, 0, 0.9)
	m._process(0.2)
	assert_eq(m._focus_id, "duck")
	assert_eq((m.world as Yard).interactables.prompt((m.world as Yard).patch.global_position), tr("E   read the plaque"))


func test_verdance_has_a_finish_of_its_own() -> void:
	_find_everything()
	Homeward.relics().clear()
	assert_false(Museum.check_complete())
	assert_true(Museum.check_verdance())
	assert_false(Museum.check_verdance(), "once")
	assert_eq(Museum.tally("verdance").x, Museum.tally("verdance").y)


func test_the_ending_opens_it_and_a_fresh_game_does_not() -> void:
	assert_false(Museum.unlocked())
	assert_false(MuseumGuide.due())
	GameState.flags[VerdanceEnding.STEP] = VerdanceEnding.STEPS[-1]
	assert_true(Museum.unlocked())
	assert_true(MuseumGuide.due())
	GameState.flags["museum_built"] = true
	assert_false(MuseumGuide.due(), "nothing to say once it stands")


func test_the_card_never_takes_the_money_for_the_way_on() -> void:
	for id: String in Museum.cost():
		assert_has(["cubes", "parts"], id)
		GameState.currencies[id] = BigNum.from_float(float(Museum.cost()[id]))
	assert_true(GameState.can_afford_all(Museum.cost()))
	assert_false(MuseumGuide.affordable(), "the Mk V comes first")
	for id: String in Museum.cost():
		GameState.currencies[id] = BigNum.from_float(float(Museum.cost()[id]) + float(Homeward.next_drive()["cost"][id]))
	assert_true(MuseumGuide.affordable())


func test_lines_and_card_fit() -> void:
	for l: String in MuseumGuide.LINES:
		assert_lte(l.length(), 60)
	assert_lt(MuseumGuide.WHY.length(), 60)
	var s: Dictionary = MuseumGuide.step()
	assert_true(s.has("_ending"), "the card never completes a goal of the story by itself")
	assert_eq(s["_yard_price"], Museum.cost())

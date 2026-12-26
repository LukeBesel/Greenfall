extends GutTest
## Saves of a finished planet: grown hexes and Thriving hexes are written short, and the
## autosave builds the hex levels on its own thread.

class QuietGarden extends Garden:
	func on_paving(s: int) -> bool:
		return s % 7 == 0

	func _update_inst(_s: int) -> void:
		pass

class Yard extends Node:
	var field: SphereField
	var planet: PlanetData
	var view: Node
	var garden: Garden
	var hex_levels: HexLevels

	func set_life(_id: int, _life: float) -> void:
		pass

## A minute to Lush instead of seven, so the whole life of a hex fits in the test.
class ShortWait extends HexLevels:
	func _load() -> void:
		_window = 60
		super()

const HEXES := 60
var _keep: Array
var _state: Array


func before_each() -> void:
	_state = [GameState.to_dict(), AutoGrow.force]
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override]
	SaveManager.dev_dir = "late_save_test"  # its own folder: never the player's saves
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	AutoGrow.force = 1
	GameState.new_game()


func after_each() -> void:
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	AutoGrow.force = _state[1]
	GameState.from_dict(_state[0])


func _yard(garden: Dictionary = {}, levels: Dictionary = {}) -> Yard:
	GameState.world = {"garden": garden} if not garden.is_empty() else {}
	GameState.orbit = {"hex_levels": levels} if not levels.is_empty() else {}
	var w: Yard = autofree(Yard.new())
	w.view = w
	var grid := SphereGrid.for_hex_size(3)
	var cells := SphereCells.new(grid.cell_count())
	for id: int in range(4, 4 + HEXES):
		cells.set_junk(id, 0.0)
	w.field = SphereField.new(grid, SphereTerrain.new(grid), cells)
	w.planet = PlanetData.new(4471, 3)
	w.planet.junk = cells.junk.duplicate()
	w.planet.state = cells.state.duplicate()
	w.garden = autofree(QuietGarden.new())
	w.garden.world = w
	w.garden.sparse = true
	w.garden.setup()
	w.hex_levels = autofree(ShortWait.new())
	w.hex_levels.world = w
	w.hex_levels.sparse = true
	w.hex_levels.celebrate = false
	w.hex_levels.setup()
	return w


## A planet lived in until most of its hexes are Thriving and some are still on their way.
func _finished() -> Yard:
	var w := _yard()
	for id: int in range(4, 4 + HEXES):
		w.hex_levels.track(id)
	seed(77)
	for s: int in 2400:
		for i: int in 4:
			w.garden._process(0.25)
			w.hex_levels._process(0.25)
	var s: int = w.garden.hex_slots[4][1]
	w.garden.slot_stage[s] = 1
	w.garden.slot_progress[s] = 0.4
	w.garden._recount(4)
	return w


func _json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


## The layout of before: every column of every hex, every history in full.
func _long(garden: Dictionary, levels: Dictionary) -> Array:
	var g := _json(garden)
	for k: String in g["cells"]:
		var e: Array = g["cells"][k]
		if str(e[2]) == "":
			var sp := Marshalls.base64_to_raw(str(e[0]))
			var pr := PackedFloat32Array()
			pr.resize(sp.size())
			g["cells"][k] = [e[0], e[1], Marshalls.raw_to_base64(Garden._full_water(sp).to_byte_array()), Marshalls.raw_to_base64(pr.to_byte_array())]
	var l := _json(levels)
	for k: String in l["rings"]:
		if str(l["rings"][k][0]) == "":
			var b := PackedByteArray()
			b.resize(int(l["window"]))
			b.fill(100)
			l["rings"][k][0] = Marshalls.raw_to_base64(b)
	return [g, l]


func test_a_finished_hex_is_saved_short_and_loads_as_it_was() -> void:
	var w := _finished()
	var g := w.garden.persist()
	var l := w.hex_levels.persist()
	var short := 0
	for k: String in g["cells"]:
		if (g["cells"][k] as Array).size() == 3:
			short += 1
	assert_gt(short, HEXES / 2, "grown hexes are written without water and growth")
	assert_eq(g["cells"]["4"].size(), 4, "a hex with a young plant keeps all four columns")
	var bare := (l["rings"] as Dictionary).values().filter(func(e: Array) -> bool: return e[0] == "").size()
	assert_gt(bare, HEXES / 2, "Thriving hexes are written without their history")
	var old := _long(g, l)
	assert_lt(JSON.stringify([g, l]).length() * 2, JSON.stringify(old).length(), "less than half the text")
	var water := w.garden.slot_water
	for pair: Array in [[_json(g), _json(l)], old]:  # today's layout, and the one of before
		var back := _yard(pair[0], pair[1])
		assert_eq(JSON.stringify(back.garden.persist()["cells"]), JSON.stringify(g["cells"]))
		assert_eq(JSON.stringify(back.hex_levels.persist()), JSON.stringify(l))
		for id: int in range(4, 4 + HEXES):
			var a: Array = Array(w.garden.hex_slots.get(id, PackedInt32Array())).map(func(s: int) -> float: return water[s])
			back.garden.ensure_hex(id)
			var b: Array = Array(back.garden.hex_slots.get(id, PackedInt32Array())).map(func(s: int) -> float: return back.garden.slot_water[s])
			if a != b:
				assert_eq(b, a, "the water of hex %d" % id)


func test_the_autosave_builds_the_same_hex_levels_on_its_thread() -> void:
	var w := _finished()
	var want := JSON.stringify(w.hex_levels.persist())
	var job := HexSaveJob.take_levels(w.hex_levels)
	var orbit := {}
	job.stand_in(orbit)
	var d := {"orbit": orbit.duplicate()}
	assert_true(GardenSaveJob.holds_shell(d), "never written before it is built")
	for s: int in 30:  # play goes on while the thread works
		w.hex_levels._process(1.0)
	w.hex_levels.levels[4] = 0
	GardenSaveJob.finish(d, [job])
	assert_false(GardenSaveJob.holds_shell(d))
	assert_eq(JSON.stringify(d["orbit"]["hex_levels"]), want, "the levels of the moment of the save")
	job.land()
	assert_eq(JSON.stringify(orbit["hex_levels"]), want, "and the game's own copy gets them too")


func test_the_crew_and_levels_are_shared_not_copied() -> void:
	var robots := {"units": [{"name": "Bolt"}]}
	robots.make_read_only()
	GameState.orbit = {"schema": 1, "robots": robots, "hex_levels": {"levels": "", "rings": {}}, "cubes": []}
	var d := GameState.to_dict()
	assert_true(is_same(d["orbit"]["robots"], robots), "read-only: shared")
	assert_true(is_same(GameState.orbit["robots"], robots), "and still in the game")
	assert_false(is_same(d["orbit"]["hex_levels"], GameState.orbit["hex_levels"]), "anything else is copied as before")
	assert_eq(d["orbit"].keys(), GameState.orbit.keys())

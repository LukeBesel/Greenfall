extends GutTest
## Memory: a planet reads and keeps what it shows itself, not what only another planet shows.

class TownGarden extends Garden:
	var town: VerdanceSite

	func _towns() -> Array:
		return [[town, Transform3D.IDENTITY]]


## The models SphereJunkView makes ready behind the loading screen for a globe with these wrecks.
func _made_ready(wrecks: Array) -> Array[String]:
	var grid := SphereGrid.for_hex_size(3)
	var field := SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
	field.landmark_defs = wrecks
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.setup(field)
	for f: Array in SphereField.FLOATERS:
		view._groups[str(f[1])] = 0  # the small junk is left out: this is about the wrecks
	var types: Dictionary = Economy.junk_types
	var lite: Dictionary = AssetLib._lite
	var looks: Dictionary = JunkLooks.data()
	Economy.junk_types = {}
	AssetLib._lite = {}
	JunkLooks._data = {}
	BuildBudget.begin(get_tree())
	await view.prepare_async()
	BuildBudget.end()
	var out: Array[String] = []
	for key: String in AssetLib._lite:
		out.append(key.get_slice("@", 0))
	Economy.junk_types = types
	AssetLib._lite = lite
	JunkLooks._data = looks
	return out


func _ids(wrecks: Array) -> Array:
	return wrecks.map(func(d: Dictionary) -> String: return str(d["id"]))


func test_verdance_makes_no_other_planets_wrecks_ready() -> void:
	var own: Array = _ids(Economy.landmarks_for(""))
	var ready_now := await _made_ready(Economy.landmarks_for(""))
	for id: String in own:
		assert_has(ready_now, id, "met while walking, it must not cost a frame")
	var strange: Array[String] = []
	for biome: String in Economy.biome_sets:
		for id: String in _ids(Economy.landmarks_for(biome)):
			if id not in own and id in ready_now and id not in strange:
				strange.append(id)
	assert_eq(strange, [] as Array[String], "wrecks that never lie on Verdance")


func test_another_planet_makes_its_own_wrecks_ready() -> void:
	var ready_now := await _made_ready([{"id": "small_lpg_tank", "count": 4}])
	assert_has(ready_now, "small_lpg_tank")
	assert_does_not_have(ready_now, "covered_car", "not among this planet's wrecks")


func test_a_flight_lets_go_of_the_last_planets_machines() -> void:
	var planet: String = OrbitPreload.planet
	var held: Array[Resource] = OrbitPreload._held
	var files: Dictionary = YardModels._files
	OrbitPreload._held = []
	YardModels._files = {}
	var stay: Array = [YardModels.PATHS[0]] + YardModels.PLANET_PATHS["anvil"]
	for path: String in stay + YardModels.PLANET_PATHS["ochre"]:
		var r := Resource.new()
		r.set_path_cache(path)
		OrbitPreload._held.append(r)
		YardModels._files[path] = {}
	OrbitPreload.planet = "anvil"
	OrbitPreload.start()
	var paths: Array = OrbitPreload._held.map(func(r: Resource) -> String: return r.resource_path)
	assert_eq(paths, stay, "Ochre's truck and excavator are not held on Anvil")
	assert_eq(YardModels._files.keys(), stay, "nor are their meshes")
	OrbitPreload.planet = planet
	OrbitPreload._held = held
	YardModels._files = files


func test_slots_on_the_same_ground_share_one_answer() -> void:
	var g: TownGarden = autofree(TownGarden.new())
	g.sparse = true
	g.town = autofree(VerdanceSite.new())
	g.town._lots.append({"c": Vector2.ZERO})
	for x: float in [0.0, 1.0, 8.5, -8.5, 20.0, 21.0, 5000.0]:
		g.slot_pos.append(Vector3(x, 0.0, 0.0))
	var want: Array = [[false, 0.12], [false, 0.12], [true, 0.0], [true, 0.0], [false, 0.0], [false, 0.0], [false, 0.0]]
	for s: int in want.size():
		assert_eq(g._ground_info(s), want[s], "slot %d" % s)
		assert_eq(g._ground_info(s), want[s], "slot %d, known by now" % s)
	for pair: Vector2i in [Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5), Vector2i(5, 6)]:
		assert_true(is_same(g._paving[pair.x], g._paving[pair.y]), "slots %d and %d" % [pair.x, pair.y])

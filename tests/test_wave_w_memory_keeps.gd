extends GutTest
## Memory: a planet reads and keeps what it shows itself, not what only another planet shows.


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

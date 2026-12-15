extends GutTest
## Codex audit #11: junk landmarks (stoves, aircon units, barrels, cans, tanks, chairs) used to stay
## on a hex for good after it was cleaned. They now go when the hex turns clean; scenery landmarks
## (covered cars, road barriers, dead trunks: data/junk.json "landmark_scenery") stay.

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _field_with(model: String) -> SphereField:
	var cells := SphereCells.new(_grid.cell_count())
	for i: int in _grid.cell_count():
		cells.junk[i] = 1.0
	var f := SphereField.new(_grid, _terrain, cells, 4471)
	f.landmark_defs = [{"id": model, "count": int(SphereField.FLAT_DISTRICT_HEXES) + 1}]  # every dirty cell rolls one
	return f


## The first cell near a fixed spot that got a landmark once made (-1 if none did).
func _landmark_cell(f: SphereField) -> int:
	var start: int = _grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	for c: int in _grid.cells_within(_grid.centers[start], 80.0):
		f.materialize(c)
		if f._cell_landmark.has(c):
			return c
	return -1


func _clean(f: SphereField, c: int) -> void:
	f.reduce_to(c, 0.0)
	f.settle(c)


func test_scenery_list_is_loaded() -> void:
	assert_true(Economy.landmark_scenery.has("covered_car"), "cars are scenery")
	assert_true(Economy.landmark_scenery.has("concrete_road_barrier"), "barriers are scenery")
	assert_true(Economy.landmark_scenery.has("dead_tree_trunk"), "trunks are scenery")
	for junk: String in ["electric_stove", "exterior_aircon_unit", "Barrel_01", "barrel_03", "metal_trash_can",
			"propane_tank", "small_lpg_tank", "plastic_monobloc_chair_01"]:
		assert_true(Economy.landmark_is_junk(junk), "%s is junk" % junk)


func test_junk_landmark_goes_when_its_hex_is_cleaned() -> void:
	var f: SphereField = _field_with("electric_stove")
	var c: int = _landmark_cell(f)
	assert_ne(c, -1, "a stove was placed")
	if c == -1:
		return
	var lm: Dictionary = f.landmarks[f._cell_landmark[c]]
	assert_true(bool(lm.get("junk", false)), "the stove is flagged as junk")
	watch_signals(f)
	_clean(f, c)
	assert_eq(f.hex_clean[c], 1, "the hex is clean")
	assert_false(f._cell_landmark.has(c), "the stove left the clean hex")
	assert_true(bool(lm.get("gone", false)), "its entry is marked gone")
	assert_signal_emitted_with_parameters(f, "landmark_cleared", [c])


func test_scenery_landmark_stays_on_a_clean_hex() -> void:
	var f: SphereField = _field_with("covered_car")
	var c: int = _landmark_cell(f)
	assert_ne(c, -1, "a car was placed")
	if c == -1:
		return
	_clean(f, c)
	assert_eq(f.hex_clean[c], 1, "the hex is clean")
	assert_true(f._cell_landmark.has(c), "the car stays as scenery")


func test_robot_ledger_clean_also_clears_junk_landmark() -> void:
	var f: SphereField = _field_with("Barrel_01")
	var c: int = _landmark_cell(f)
	assert_ne(c, -1, "a barrel was placed")
	if c == -1:
		return
	f.cells.junk[c] = 0.0
	f.cells.set_state(c, 1)
	assert_true(SphereWork.sync_clean(f.cells, f, c), "the ledger turns the hex clean")
	assert_false(f._cell_landmark.has(c), "the barrel went with it")


func test_clean_hex_never_rolls_a_junk_landmark_later() -> void:
	var f: SphereField = _field_with("propane_tank")
	var start: int = _grid.cell_at(Vector3(-0.5, 0.4, 0.7).normalized())
	f.cells.junk[start] = 0.0
	f.cells.set_state(start, 1)
	f.materialize(start)
	assert_false(f._cell_landmark.has(start), "no tank on ground that was already clean")


func test_precleaned_cells_keep_the_same_scenery_without_regrowing_debris() -> void:
	var original := _field_with("concrete_road_barrier")
	var c := _landmark_cell(original)
	assert_ne(c, -1)
	if c == -1:
		return
	var landmark: Dictionary = original.landmarks[original._cell_landmark[c]]
	_clean(original, c)
	var reloaded := _field_with("concrete_road_barrier")
	reloaded.cells.set_junk(c, 0.0)
	reloaded.materialize(c)
	assert_true(reloaded._cell_landmark.has(c), "a visit after cleanup should preserve the barrier")
	if reloaded._cell_landmark.has(c):
		var after: Dictionary = reloaded.landmarks[reloaded._cell_landmark[c]]
		assert_eq(after.pos, landmark.pos)
		assert_eq(after.yaw, landmark.yaw)
	var debris := _field_with("electric_stove")
	debris.cells.set_junk(c, 0.0)
	debris.materialize(c)
	assert_false(debris._cell_landmark.has(c))

extends GutTest
## [F082] A robot clears a hex while Lumi digs its buried part: the part pays once in every
## order and across a save, and stays findable when the ground under it changes.

const Ledger := preload("res://systems/fable/f082/part_ledger.gd")
const HOME := 100

var grid: SphereGrid
var _old: Array


func before_all() -> void:
	grid = SphereGrid.for_freq(32, GlobeSpec.HEX_M)


func before_each() -> void:
	_old = [GameState.stats, GameState.orbit, GameState.currencies, GameState.flags]
	GameState.stats = {}
	GameState.orbit = {}
	GameState.flags = {}
	GameState.currencies = {"parts": BigNum.zero()}


func after_each() -> void:
	GameState.stats = _old[0]
	GameState.orbit = _old[1]
	GameState.currencies = _old[2]
	GameState.flags = _old[3]


func _world(saved: Dictionary = {}, junk: Variant = null, avoid: Callable = Callable()) -> SphereField:
	var cells := SphereCells.new(grid.cell_count())
	if junk is PackedFloat32Array:
		cells.junk = junk
	var f: SphereField = autofree(SphereField.new(grid, SphereTerrain.new(grid), cells, 4471))
	if avoid.is_valid():
		f.part_avoid = avoid
	if not saved.is_empty():
		assert_true(f.apply_dict(saved))
	return f


## A dirty land hex near the yard with one buried part, and that part's key.
func _pick(f: SphereField) -> int:
	for c: int in grid.cells_around(HOME, 6):
		if not f.cells.is_dirty(c):
			continue
		f.materialize(c)
		if f.parts_in(c).size() == 1:
			return Ledger.key_of(f, f.parts_in(c)[0])
	return -1


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


## What Detector.dig's last callback and Patch._on_part_found do to the save: mark, then pay.
func _dig_lands(f: SphereField, key: int) -> float:
	return Ledger.claim(f, key)


func _robot_clears(f: SphereField, cell: int) -> void:
	f.cells.set_junk(cell, 0.0)  # SphereCrew.work_cell's write


func test_every_order_of_dig_clear_and_save_pays_the_part_once(order: Array = use_parameters([
		["dig", "clear"], ["clear", "dig"], ["dig", "save", "clear"], ["clear", "save", "dig"], ["dig", "clear", "save", "dig"],
		["save", "dig", "clear", "save", "dig", "save"], ["clear", "save", "save", "dig", "dig"], ["dig", "save", "dig", "clear", "save", "dig"]])) -> void:
	var f := _world()
	var key := _pick(f)
	assert_gte(key, 0)
	var cell := key >> 2
	var worth := float(Ledger.ledger(f, PackedInt32Array([cell]))[key]["value"])
	for step: String in order:
		match step:
			"dig":
				_dig_lands(f, key)
			"clear":
				_robot_clears(f, cell)
			"save":  # Continue: a new field from the save, the hex made again
				var saved: Dictionary = JSON.parse_string(JSON.stringify(f.to_dict()))
				f = _world(saved, f.cells.junk)
				f.materialize(cell)
		assert_lte(_parts(), worth, "never more than its worth")
	assert_eq(_parts(), worth, "paid once")
	assert_true(Ledger.is_claimed(f, key))
	assert_eq(f.nearest_part(f.part_pos[Ledger.index_of(f, key)], 5.0), -1, "and it no longer answers the detector")


func test_a_part_under_a_hex_the_crew_cleared_is_still_there_to_find() -> void:
	var f := _world()
	var key := _pick(f)
	var cell := key >> 2
	var worth := float(Ledger.ledger(f, PackedInt32Array([cell]))[key]["value"])
	_robot_clears(f, cell)
	assert_eq(_parts(), 0.0, "clearing the hex pays nothing for what is buried")
	var again := _world(JSON.parse_string(JSON.stringify(f.to_dict())), f.cells.junk)
	again.materialize(cell)
	assert_false(again.cells.is_dirty(cell))
	var i := Ledger.index_of(again, key)
	assert_gte(i, 0, "a clean hex still gets its buried part when it is made")
	assert_eq(again.nearest_part(again.part_pos[i], 1.0), i, "the detector finds it")
	assert_eq(_dig_lands(again, key), worth)


func test_when_the_ground_changes_the_part_moves_and_keeps_its_claim() -> void:
	# A building or a yard keep-out now covers the old spot (SphereField.part_avoid): the
	# part is put on the nearest open ground at the next load, under the same key.
	var f := _world()
	var key := _pick(f)
	var cell := key >> 2
	var old: Vector3 = f.part_pos[Ledger.index_of(f, key)]
	var saved: Dictionary = JSON.parse_string(JSON.stringify(f.to_dict()))
	var avoid := func(d: Vector3) -> bool: return d.angle_to(old.normalized()) * grid.radius_m < 6.0
	var moved := _world(saved, f.cells.junk, avoid)
	moved.materialize(cell)
	var i := Ledger.index_of(moved, key)
	assert_gte(i, 0)
	var now: Vector3 = moved.part_pos[i]
	assert_gt(now.normalized().angle_to(old.normalized()) * grid.radius_m, 5.9, "moved clear of the new obstacle")
	assert_lt(now.normalized().angle_to(old.normalized()) * grid.radius_m, 14.0, "and not far")
	assert_eq(moved.nearest_part(now, 1.0), i, "findable where it now lies")
	assert_eq(float(Ledger.ledger(moved, PackedInt32Array([cell]))[key]["value"]), float(Ledger.ledger(f, PackedInt32Array([cell]))[key]["value"]), "same part, same worth")
	# Dug before the change: still claimed after it, wherever it would lie now.
	_dig_lands(f, key)
	var paid := _parts()
	var after := _world(JSON.parse_string(JSON.stringify(f.to_dict())), f.cells.junk, avoid)
	after.materialize(cell)
	assert_true(Ledger.is_claimed(after, key))
	assert_eq(_dig_lands(after, key), 0.0)
	assert_eq(_parts(), paid)

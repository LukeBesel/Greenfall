extends GutTest
## O168 (docs/opus/O168.md): a base growing over cells of its region must not move the collectibles
## planned there. EasterEggs.plan_spots_cells (eggs, and the first plan of each keepsake) draws its
## cell from a list filtered by hex_hub, so one cell turning hub ground (a level-up's footprint
## probe, SiteManager._clear_cell) reshuffles every later spot of the plan. Real SphereField on a
## real level-7 grid; the frame is a Node3D on the hub cell, as HubFrame stands on a site.

var _grid: SphereGrid
var _field: SphereField
var _frame: Node3D
var _region := PackedInt32Array()
const IDS: Array[String] = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j"]


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	var terrain := SphereTerrain.new(_grid, 4471)
	var cells := SphereCells.new(_grid.cell_count())
	for i: int in _grid.cell_count():
		cells.junk[i] = 1.0
	_field = SphereField.new(_grid, terrain, cells, 4471)


func before_each() -> void:
	var hub: int = _grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	_region = _grid.cells_around(hub, SiteManager.REGION_RINGS)
	for c: int in _region:
		_field.hex_hub[c] = 0
	_frame = Node3D.new()
	add_child_autofree(_frame)
	var at: Vector3 = _field.terrain.ground(_grid.centers[hub])
	_frame.global_transform = Transform3D(SphereGrid.frame(at.normalized()), at)


func _plan() -> Array[Dictionary]:
	var defs := {}
	for id: String in IDS:
		defs[id] = {"parts": 1}
	return EasterEggs.plan_spots_cells(_frame, _field, _region, IDS, defs, [Vector3.ZERO], 4471 + 9091)


func test_spots_stay_when_unrelated_cells_turn_hub_ground() -> void:
	var before := _plan()
	assert_eq(before.size(), IDS.size(), "every egg placed")
	var used := {}
	for p: Dictionary in before:
		used[int(p["hex"])] = true
	var flipped := 0
	for c: int in _region:  # six cells the plan did not use turn hub ground (a base level-up)
		if flipped < 6 and not used.has(c) and not _field.is_water(c):
			_field.hex_hub[c] = 1
			flipped += 1
	var after := _plan()
	var moved := 0
	for k: int in mini(before.size(), after.size()):
		if (before[k]["pos"] as Vector3).distance_to(after[k]["pos"]) > 0.01:
			moved += 1
	gut.p("[o168] %d of %d egg spots moved after %d unused cells became hub ground" % [moved, before.size(), flipped])
	assert_eq(after.size(), before.size(), "every egg still placed")
	assert_eq(moved, 0, "no spot moves when only cells it did not use turn hub ground")


func test_a_spot_on_new_hub_ground_moves_off_it() -> void:
	var before := _plan()
	var hx: int = int(before[0]["hex"])
	_field.hex_hub[hx] = 1
	var after := _plan()
	for p: Dictionary in after:
		assert_ne(int(p["hex"]), hx, "nothing planned on hub ground")

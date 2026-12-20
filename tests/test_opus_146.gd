extends GutTest
## O146 (docs/opus/O146.md): pickup reach next to buildings. The real-planet measurement is
## tools/opus/o146/edge_probe.gd; these pin the two rules it found the result rests on.

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _field() -> SphereField:
	var cells := SphereCells.new(_grid.cell_count())
	for c: int in _grid.cell_count():
		cells.set_junk(c, 1.0)
	return SphereField.new(_grid, _terrain, cells, 4471)


## TargetReach (guides, audits) asks for a free standing point within REACH_M of a target. Lumi's
## scoop reaches scoop_reach from SCOOP_AHEAD in front of him. If TargetReach ever asked for less
## than the scoop gives, a guide could send Lumi to a piece he can't take; today it asks for more.
func test_target_reach_is_no_looser_than_the_scoop() -> void:
	var reach: float = float(JSON.parse_string(FileAccess.get_file_as_string("res://data/patch.json"))["stats"]["scoop_reach"])
	print("[o146] TargetReach.REACH_M %.2f m, scoop %.2f m + %.2f m ahead" % [TargetReach.REACH_M, reach, Patch.SCOOP_AHEAD])
	assert_true(TargetReach.REACH_M <= reach + Patch.SCOOP_AHEAD)


## The scoop picks by geometry only: nothing in SphereField.find_scoop_target_sized looks at
## colliders, so a piece just behind a thin wall is taken from the other side (69 of 65,432
## building-edge pieces round Verdance's town 1 could only be taken that way).
func test_scoop_has_no_wall_test() -> void:
	var f := _field()
	var c: int = _grid.cell_at(Vector3(0.4, 0.6, -0.7).normalized())
	f.materialize(c)
	var pid: int = f.pieces_in(c)[0]
	var p: Vector3 = f.piece_pos[pid]
	var up: Vector3 = p.normalized()
	var fr: Basis = SphereGrid.frame(up)
	var stand: Vector3 = _terrain.ground((p - fr.x * 1.6).normalized())
	var origin: Vector3 = stand + up * 0.2 + fr.x * Patch.SCOOP_AHEAD
	var got: int = f.find_scoop_target_sized(origin, fr.x, 2.4, 1.4, 99)
	assert_ne(got, -1, "a piece 1.6 m ahead is in the scoop")
	var m: Dictionary = {}
	for e: Dictionary in f.get_script().get_script_method_list():
		if e["name"] == "find_scoop_target_sized":
			m = e
	var names: Array = (m.get("args", []) as Array).map(func(a: Dictionary) -> String: return str(a["name"]))
	print("[o146] find_scoop_target_sized(%s): no space or collider argument" % ", ".join(names))
	assert_false(names.has("space"), "the scoop takes no physics space: no wall test")

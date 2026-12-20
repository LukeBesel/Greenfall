extends GutTest
## [X020] No digging (Lucas, 15 Dec: "Digging should not be part of the game"; Parts are found
## inside the junk only, by Lumi and the one parts-finder robot).
##
## Runs on the base (6762a034) and with tools/opus/x020/no_digging.diff applied:
## - base: pins that the dig loop is dormant for a player (the detector never listens without the
##   --detector-on dev hook, so E never digs and no "dig" prompt or signal hint can appear), while
##   buried parts are still rolled and saved;
## - diff: nothing is buried, the detector cannot dig even with a target, and an old save's
##   "parts_found" keys still load and are written back unchanged.

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _field() -> SphereField:
	return SphereField.new(_grid, _terrain, SphereCells.new(_grid.cell_count()), 4471)


func _cells(n: int) -> PackedInt32Array:
	var start: int = _grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	return _grid.cells_around(start, 14).slice(0, n)


func _diff_applied() -> bool:
	return FileAccess.get_file_as_string("res://planet/orbit/sphere_field.gd").contains("static var BURY_PARTS")


func test_detector_is_off_for_a_player() -> void:
	var det := PartDetector.new()
	add_child_autofree(det)
	assert_false(det.is_processing(), "the detector never listens in play (no target, no signal)")
	assert_eq(det.target, -1)
	assert_false(det.can_dig(), "nothing to dig without a target")
	assert_false(PartDetector.strong_signal(null))


func test_buried_parts_on_this_build() -> void:
	var f := _field()
	for c: int in _cells(300):
		f.materialize(c)
	if _diff_applied():
		assert_eq(f.part_pos.size(), 0, "[diff] nothing is buried")
		assert_eq(f.nearest_part(f.grid.centers[_cells(1)[0]] * _grid.radius_m, 50.0), -1)
	else:
		assert_gt(f.part_pos.size(), 0, "[base] parts are still rolled (dormant: the detector never listens)")


func test_with_a_forced_target_the_diff_cannot_dig() -> void:
	if not _diff_applied():
		pass_test("[base] skipped: tests/test_guide_clarity.gd pins the dig with a forced target")
		return
	var det := PartDetector.new()
	add_child_autofree(det)
	det.target = 0
	det.strength = 1.0
	assert_false(det.can_dig(), "[diff] no dig even if old code sets a target")


func test_old_save_parts_found_keys_load_and_round_trip() -> void:
	# An old save: the keys of three dug parts (cell * 4 + k), as SphereField.to_dict wrote them.
	var keys := PackedInt32Array([_cells(3)[0] * 4, _cells(3)[1] * 4 + 1, 123456 * 4 + 3])
	keys.sort()
	var old := {"seed": 4471, "parts_found": Marshalls.raw_to_base64(keys.to_byte_array()), "unlocked": ""}
	var f := _field()
	assert_true(f.apply_dict(old), "an old globe field dict loads")
	for c: int in _cells(200):
		f.materialize(c)
	var back: Dictionary = f.to_dict()
	var got: PackedInt32Array = Marshalls.base64_to_raw(str(back["parts_found"])).to_int32_array()
	assert_eq(got, keys, "the old keys are written back unchanged (ignored, not lost)")
	assert_eq(int(back["seed"]), 4471)
	# Junk is unaffected by the change: the same cells give the same pieces.
	var g := _field()
	for c: int in _cells(200):
		g.materialize(c)
	assert_eq(g.piece_pos.size(), f.piece_pos.size(), "same pieces with or without the old keys")


## Shapes a real save can hold: empty (nothing dug) and missing (older field dicts). A non-base64
## string also loads but logs an engine b64_decode error (pre-existing; see docs/opus/X020.md).
func test_empty_or_missing_parts_found_loads() -> void:
	for d: Dictionary in [{"seed": 4471, "parts_found": ""}, {"seed": 4471}]:
		var f := _field()
		f.apply_dict(d)
		for c: int in _cells(50):
			f.materialize(c)
		assert_true(f.to_dict().has("parts_found"), "loads %s" % str(d))

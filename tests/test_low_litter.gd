extends GutTest
## Low: a hex's bottles and cans are one batch, with every piece where it was.

var _was: int


func before_each() -> void:
	_was = Settings.quality


func after_each() -> void:
	Settings.quality = _was as Settings.Quality
	Settings.changed.emit()


func test_bottles_and_cans_share_a_batch_on_low_and_lie_where_they_did() -> void:
	Settings.quality = Settings.Quality.LOW
	var lit := SphereLitter.new()
	lit.set_process(false)
	add_child_autofree(lit)
	await lit._build_meshes()
	assert_true(lit._pair)
	lit.grid = SphereGrid.for_hex_size(5, 10.0)
	lit.terrain = SphereTerrain.new(lit.grid, 4471)
	lit._job_ctx = {"q": 0, "n_mesh": 4, "pair": false, "rem": {1000: 0.0}}
	var apart: Dictionary = lit._compute_cell(1000)
	lit._job_ctx["pair"] = true
	var data: Dictionary = lit._compute_cell(1000)
	var bottles: PackedVector3Array = apart["pts"][1]
	var cans: PackedVector3Array = apart["pts"][2]
	assert_gt(bottles.size(), 0)
	assert_gt(cans.size(), 0)
	assert_eq((data["pts"][2] as PackedVector3Array).size(), 0)
	assert_eq(data["pts"][3], apart["pts"][3])
	var both: PackedVector3Array = data["pts"][1]
	assert_eq(both.size(), bottles.size() + cans.size())
	for i: int in both.size():
		var is_can: bool = data["bufs"][1][i * 16 + 12] > 0.5
		assert_true(both[i] in (cans if is_can else bottles))
	lit._apply_cell(1000, data)
	assert_eq((lit._cell[1000]["mms"] as Array).size(), 3)

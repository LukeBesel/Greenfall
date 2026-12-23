extends GutTest
## Another preset picked in the pause menu: the junk already there takes on that preset's ring of full
## shapes (planet/orbit/sphere_junk_view.gd). It kept the ring of the preset the world was built with.

const EYE_M: float = 30.0  # past the ring of Low, inside the one of Medium

var _was: int = 0


func before_each() -> void:
	_was = Settings.quality


func after_each() -> void:
	Settings.quality = _was
	Settings.changed.emit()


func _pick(q: int) -> void:
	Settings.quality = q
	Settings.changed.emit()


func test_the_junk_follows_the_preset_while_the_game_runs() -> void:
	_pick(Settings.Quality.LOW)
	var grid := SphereGrid.for_hex_size(7, 10.0)
	var field := SphereField.new(grid, SphereTerrain.new(grid, 4471), SphereCells.new(grid.cell_count()), 4471)
	var middle: int = grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	var cells: PackedInt32Array = grid.cells_around(middle, 1)
	for c: int in cells:
		field.materialize(c)
	var eye := Camera3D.new()
	add_child_autofree(eye)
	eye.global_position = field.hex_center(middle) + field.hex_center(middle).normalized() * EYE_M
	eye.current = true
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.setup(field)
	view.rebuild(cells)
	view.flush()
	view.update_bands(eye.global_position)
	assert_gt(view.counts().y, 0, "there is junk")
	assert_eq(view.counts().x, 0, "Low: none of it in full from here")
	_pick(Settings.Quality.MEDIUM)
	view.update_bands(eye.global_position)
	assert_gt(view.counts().x, 0, "Medium: the nearest in full, though the camera did not move")


func test_both_rings_are_those_of_the_preset() -> void:
	_pick(Settings.Quality.LOW)
	var grid := SphereGrid.for_hex_size(5, 10.0)
	var field := SphereField.new(grid, SphereTerrain.new(grid, 4471), SphereCells.new(grid.cell_count()), 4471)
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.setup(field)
	for q: int in [Settings.Quality.MEDIUM, Settings.Quality.ULTRA, Settings.Quality.LOW]:
		_pick(q)
		assert_eq(view.near_radius, JunkLod.NEAR_RADIUS[q], "preset %d" % q)
		assert_eq(view.heavy_radius, JunkLod.HEAVY_RADIUS[q], "heavy models, preset %d" % q)

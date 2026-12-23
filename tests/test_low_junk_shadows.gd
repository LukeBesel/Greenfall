extends GutTest
## Small pieces cast no shadow on Low; piles, and every other preset, keep theirs.

var _was: int


func before_each() -> void:
	_was = Settings.quality


func after_each() -> void:
	Settings.quality = _was as Settings.Quality
	Settings.changed.emit()


func test_small_shadows_go_on_low_only() -> void:
	Settings.quality = Settings.Quality.LOW
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.4
	var small := InstancePool.caster(box)
	add_child_autofree(small)
	assert_eq(small.layers, 0)
	Settings.quality = Settings.Quality.HIGH
	Settings.changed.emit()
	assert_eq(small.layers, 1)
	var heap := InstancePool.caster(box, false)
	add_child_autofree(heap)
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	assert_eq(heap.layers, 1, "a pile keeps its shadow")

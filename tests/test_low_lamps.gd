extends GutTest
## On Low the dead lamps of all hexes share one batch; a hex's own batch shows once it has power.

var _was: int


func before_each() -> void:
	_was = Settings.quality


func after_each() -> void:
	Settings.quality = _was as Settings.Quality
	Settings.changed.emit()


func test_dead_lamps_share_one_batch_on_low_and_light_up_on_their_own() -> void:
	Settings.quality = Settings.Quality.LOW
	var p := StreetPower.new()
	add_child_autofree(p)
	p.setup(null, null, 1)
	p.add_bulbs([[Transform3D(Basis.IDENTITY, Vector3(3, 4, 0)), Color.WHITE], [Transform3D(Basis.IDENTITY, Vector3(8, 4, 0)), Color.WHITE]])
	p.apply(false)
	var heads := p.get_node("LampHeads-1") as MultiMeshInstance3D
	var pool := p.get_node("LampPools-1") as MultiMeshInstance3D
	var dead := p.get_node("DeadHeads") as MultiMeshInstance3D
	assert_false(heads.visible)
	assert_false(pool.visible)
	assert_true(dead.visible)
	assert_eq(dead.multimesh.instance_count, 2)
	Settings.quality = Settings.Quality.HIGH
	Settings.changed.emit()
	assert_true(heads.visible, "the other presets keep a batch a hex")
	assert_false(dead.visible)
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	assert_true(dead.visible)
	p.set_hub_level(3, true)
	assert_true(heads.visible, "its own batch flickers on")
	assert_false(dead.visible)
	p._last_sheen = 1.0
	p._show_pools()
	assert_true(pool.visible)

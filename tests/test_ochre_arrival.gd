extends GutTest
## A flight to another planet on a slow computer: the ship's picture on the loading screen is taken
## again until it is whole, and the floor of the pad is waited for behind that screen, not after it.

const Flight := preload("res://ui/loading_flight.gd")


func test_the_ship_is_pictured_again_while_the_load_stands_still() -> void:
	var view := Flight.new()
	add_child_autofree(view)
	for again: float in Flight.RETAKES:
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		view._born_ms = Time.get_ticks_msec() - int(again * 1000.0) - 1
		view.track(0.5, true)
		assert_eq(view.render_target_update_mode, SubViewport.UPDATE_ONCE, "a new picture after %.1f s" % again)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.track(0.5, true)
	assert_eq(view.render_target_update_mode, SubViewport.UPDATE_DISABLED, "and then a struggling computer is left alone")


func test_a_floor_that_never_comes_does_not_keep_the_loading_screen() -> void:
	var grid := SphereGrid.for_hex_size(5)
	var streamer := SphereStreamer.new()
	add_child_autofree(streamer)
	streamer.setup(grid, SphereTerrain.new(grid, 4471), SphereCells.new(grid.cell_count()), null, true)
	streamer.set_process(false)
	var from := Time.get_ticks_msec()
	await streamer.settle_landing(Vector3.UP * grid.radius_m, 0, 200)
	assert_between(Time.get_ticks_msec() - from, 200, 5000)

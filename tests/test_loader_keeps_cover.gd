extends GutTest
## The travel picture stays until the planet is built. On flights to Tidewell, Rime and Anvil it left
## after a second, because the shaders made for the next planet were waited for in frames that the
## build didn't count: a black screen for half a minute.


class Builder:
	extends Node
	var building: bool = true


var _was: Node


func before_each() -> void:
	_was = get_tree().current_scene


func after_each() -> void:
	BuildBudget.end()
	get_tree().current_scene = _was


func _building_scene() -> Builder:
	var sc := Builder.new()
	get_tree().root.add_child(sc)
	autoqfree(sc)
	get_tree().current_scene = sc
	return sc


func _loader() -> LoadingScreen:
	var l := LoadingScreen.new()
	add_child_autoqfree(l)
	l._build_still_ms = Time.get_ticks_msec()
	return l


func test_the_cover_stays_while_a_builder_waits_longer_than_a_second() -> void:
	var sc: Builder = _building_scene()
	var l: LoadingScreen = _loader()
	BuildBudget.begin(get_tree())
	for i: int in 600:
		if not l._still_building():
			fail_test("the cover left after %d frames" % i)
			break
	sc.building = false
	assert_false(l._still_building(), "built: the cover may go")


func test_a_build_that_died_still_lets_the_player_in() -> void:
	_building_scene()
	var l: LoadingScreen = _loader()
	BuildBudget.begin(get_tree())
	l._still_building()
	l._build_still = 100
	l._build_still_ms -= int(LoadingScreen.BUILD_STILL_S * 1000.0) + 1
	assert_false(l._still_building())
	assert_push_error("the scene stopped building")


## What run() does on a flight to a planet with shaders of its own.
func test_shaders_made_for_the_next_planet_count_as_building() -> void:
	var b: BuildBudget = BuildBudget.begin(get_tree())
	var frames_worked: Array[int] = [0]
	await ShaderPreheat._counted(func() -> void:
		for i: int in 90:
			await get_tree().process_frame
			frames_worked[0] += 1)
	assert_eq(frames_worked[0], 90, "waited for all of it")
	assert_gt(b.frames, 60, "each of those frames counted")


func test_the_flights_planets_have_shaders_of_their_own() -> void:
	for id: String in ["tidewell", "rime", "anvil"]:
		assert_gt(ShaderPreheat._of_planet(id).size(), 0, id)
	var run: String = FileAccess.get_file_as_string("res://systems/shader_preheat.gd").get_slice("static func run(", 1).get_slice("\nstatic func", 0)
	assert_false(run.contains("await _next_planet()"), "waited for outside the build's frames")


func test_the_bar_moves_while_the_scene_file_loads() -> void:
	assert_almost_eq(LoadingScreen.waiting(0.0), 0.04, 0.001)
	var last: float = 0.0
	for t: int in range(0, 200, 10):
		assert_gt(LoadingScreen.waiting(t), last)
		last = LoadingScreen.waiting(t)
	assert_gt(LoadingScreen.waiting(100.0), 0.14)
	assert_lt(last, 0.18, "never past the next stage")


## A first flight on an old Mac: nine frames of 8.5 s each while the scene file loads. The bar stood at 10%.
func test_the_bar_keeps_the_real_time_through_long_frames() -> void:
	var shown: float = 0.04
	for i: int in 9:
		shown = LoadingScreen.progress_step(shown, LoadingScreen.waiting(8.5 * float(i + 1)), 8.5)
	assert_almost_eq(shown, LoadingScreen.waiting(76.5), 0.001, "where the time says")
	assert_gt(shown, 0.13)
	var run: String = FileAccess.get_file_as_string("res://ui/loading_screen.gd")
	assert_true(run.contains("waiting((Time.get_ticks_msec() - _shown_ms) / 1000.0)"), "fed from the real clock")

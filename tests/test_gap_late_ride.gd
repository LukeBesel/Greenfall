extends GutTest
## A ride on a late work (systems/late/late_ride.gd) takes Lumi out of play. Whatever ends it, he must be back
## on his feet with his keys, his camera and the panels, and a save in the middle must not leave him in the
## air. On the stage of tools/late_ride_test.gd, which rides the real slide from end to end.


class Stage extends "res://tools/late_ride_test.gd":
	var test: GutTest

	func _run() -> void:  # only its little round world
		pass

	func ok(good: bool, what: String) -> void:
		test.assert_true(good, what)


var _stage: Stage
var _radius: float
var _orbit: Dictionary


func before_each() -> void:
	_radius = JunkCube.planet_radius
	_orbit = GameState.orbit
	_stage = Stage.new()
	_stage.test = self
	JunkCube.planet_radius = _stage.R
	add_child_autofree(_stage)
	await _stage._set_up(Vector3(0.42, 0.61, -0.35).normalized(), 0.8, true)


func after_each() -> void:
	JunkCube.planet_radius = _radius
	GameState.orbit = _orbit
	get_tree().paused = false


func _busy() -> bool:
	return bool(_stage.ride.call("busy"))


## Along the slide, some way above the ground.
func _to_the_slide() -> void:
	_stage.lumi.global_position = _stage.model.global_transform * Vector3(0, 20, 0)  # up the tower on foot
	assert_true(bool(_stage.ride.call("start", true)))
	assert_true(await wait_until(func() -> bool: return float(_stage.ride.get("s")) > 3.0, 5.0), "he slides")
	assert_gt(_stage.surf.altitude(_stage.lumi.global_position), 5.0)


func test_a_key_ends_it_on_the_ground_at_the_far_end() -> void:
	assert_true(bool(_stage.ride.call("start")))
	assert_false(_stage.lumi.can_process(), "out of play")
	assert_true(Subtitles.race_holds, "small notices wait until he is down")
	assert_false(bool(_stage.ride.call("start")), "one ride at a time")
	assert_true(await wait_until(func() -> bool: return float(_stage.ride.get("clock")) > 1.2, 5.0), "on the lift")
	await _stage._press(&"pause")
	assert_true(await wait_until(func() -> bool: return not _busy(), 3.0), "Esc ends it")
	var at: Vector3 = _stage.model.global_transform.affine_inverse() * _stage.lumi.global_position
	assert_gt(at.z, 69.0, "he stands where the slide ends")
	await _stage._all_back("ended early")
	assert_false(Subtitles.race_holds, "and come then")


func test_a_ride_that_is_taken_away_puts_him_back_where_he_got_on() -> void:
	var stood: Vector3 = _stage.lumi.global_position
	assert_true(bool(_stage.ride.call("start")))
	assert_true(await wait_until(func() -> bool: return float(_stage.ride.get("clock")) > 1.5, 5.0))
	assert_gt(_stage.surf.altitude(_stage.lumi.global_position), 2.0, "he is on his way up")
	_stage.model.queue_free()
	await _stage._ticks(3)
	assert_lt(_stage.lumi.global_position.distance_to(stood), 0.8)
	assert_eq(_stage.w.interactables.count(), 0, "no prompt is left behind")
	await _stage._all_back("the ride taken away")
	assert_false(Subtitles.race_holds)


func test_a_save_on_the_way_down_has_him_on_the_ground() -> void:
	await _to_the_slide()
	_stage.w.persist_save()  # as SaveManager does: the world first, then what stands in it
	_stage.ride.call("persist_save")
	var at: Array = GameState.orbit["lumi"]["at"]
	assert_lt(absf(float(at[3])), 0.5, "not up in the air")
	var foot: Vector3 = _stage.model.global_transform * (_stage.model.call("ride_lift")[0] as Vector3)
	assert_lt(_stage.surf.ground(Vector3(at[0], at[1], at[2])).distance_to(foot), 1.0, "at the foot of the lift")
	assert_true(_busy(), "the ride goes on")
	# The whole world goes (another planet, the title) with him still on it.
	await _stage._tear_down()
	assert_false(is_instance_valid(_stage.ride))


func test_the_pause_menu_keeps_the_keys_until_it_closes() -> void:
	await _to_the_slide()
	var keys := _stage.lumi.input as PlayerInput
	get_tree().paused = true
	_stage.w.screen = true
	var s: float = _stage.ride.get("s")
	for i: int in 20:
		await get_tree().process_frame
	assert_eq(float(_stage.ride.get("s")), s, "the ride waits")
	get_tree().paused = false
	_stage.w.screen = false
	keys.enabled = true  # as the menu does when it closes
	await _stage._ticks(3)
	assert_true(_busy())
	assert_false(keys.enabled, "the ride still has them")
	_stage.w.screen = true  # another screen is up when the ride ends
	_stage.ride.call("finish")
	assert_true(await wait_until(func() -> bool: return not _busy(), 3.0))
	assert_false(keys.enabled, "that screen gives them back itself")
	assert_true(_stage.lumi.can_process())
	assert_eq(_stage.cam.target, _stage.lumi, "the camera follows him again")
	assert_true(_stage.cam.is_processing())
	assert_true(_stage.w.hud.visible, "and the panels are back")

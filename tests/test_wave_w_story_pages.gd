extends GutTest
## Juno's pages with the goals and with the robots from above leave the game running, like the map.
## The story films knew the map but not the pages: one began over them, and in the film the page's
## keys still opened other screens and gave Lumi's controls back. The Cradle's answer
## (systems/bloom.gd) did not know the map either. All of them wait now (StoryScene.screen_up).
## Builds the real world once (scenes/slice.tscn, fresh, no film).

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var up := func() -> bool:
		return _world.get("orbit") != null and _so().layers != null and _world.get("codex") != null \
			and _world.get("core_charge") != null and HomewardDirector.of(_world) != null
	await _wait(up, 240.0)
	for k: int in 30:
		await get_tree().physics_frame


func after_all() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func after_each() -> void:
	_hub().close()
	_so().set_input(true)
	await get_tree().physics_frame


func _wait(until: Callable, s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(until.call()):
		if Time.get_ticks_msec() - t0 > s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _hub() -> JunoHub:
	return JunoHub.of(_world)


func _core() -> CoreCharge:
	return _world.get("core_charge") as CoreCharge


func _free_for_a_film() -> bool:
	return HomewardDirector.of(_world)._quiet() and _core()._quiet() and not (_world.get_node("Bloom") as Bloom)._busy_story()


func test_no_story_film_starts_over_one_of_the_pages() -> void:
	assert_true(await _wait(_free_for_a_film, 20.0), "in play every film may start")
	for id: String in ["goals", "robots", "map"]:
		assert_true(_hub().open(id), id)
		await get_tree().physics_frame
		assert_eq(_hub().page, id)
		assert_false(HomewardDirector.of(_world)._quiet(), "%s: the ending and the restored moments wait" % id)
		assert_false(_core()._quiet(), "%s: the Bloom Core memories wait" % id)
		assert_true((_world.get_node("Bloom") as Bloom)._busy_story(), "%s: the Cradle's answer waits" % id)
		_hub().close()
		await get_tree().physics_frame
		assert_true(await _wait(_free_for_a_film, 20.0), "%s closed: free again" % id)


func test_a_moment_that_came_due_plays_once_the_page_is_closed() -> void:
	assert_true(await _wait(_free_for_a_film, 20.0))
	assert_true(_hub().open("robots"))
	_core()._pending.append(50)
	await _wait(func() -> bool: return false, CoreCharge.CHECK_S * 2.0 + 0.5)
	assert_eq(_core()._pending.size(), 1, "it waits as long as the page is up")
	_hub().close()
	assert_true(await _wait(func() -> bool: return _core()._pending.is_empty(), 20.0), "and is not lost")
	await _wait(func() -> bool: return not bool(_core()._busy), 10.0)

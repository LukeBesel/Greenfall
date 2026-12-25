extends GutTest
## Lumi's Bloom Core beats (story/core_charge.gd; the 25% beat is a letterboxed memory, story/cine.gd)
## waited only for pausing screens. The map (M) and the rocket's list don't pause the game, so the
## film started under the map: the map then took Esc, closing it gave Lumi's controls back in the
## middle of the film, and the film's end gave them back under the map. A beat waits for those
## screens to close. Builds the real world once (scenes/slice.tscn, fresh, no film).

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
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or (_world.get("orbit") as SliceOrbit).layers == null or _world.get("core_charge") == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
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


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _close_all() -> void:
	var so: SliceOrbit = _so()
	if so.layers.survey.is_open:
		so.layers.survey.close_view()
	if so.sites and so.sites.picker and so.sites.picker.is_open:
		so.sites.picker.close()
	so.set_input(true)
	for k: int in 4:
		await get_tree().physics_frame


func test_a_beat_may_play_in_play() -> void:
	await _close_all()
	var cc: CoreCharge = _world.get("core_charge")
	assert_true(bool(cc.call("_quiet")), "with nothing on screen a Bloom Core beat may play")


func test_a_beat_waits_for_the_map() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	var cc: CoreCharge = _world.get("core_charge")
	so.layers.open_survey()
	await get_tree().physics_frame
	assert_true(so.layers.survey.is_open, "the map is open")
	assert_false(bool(cc.call("_quiet")), "a Bloom Core beat does not start under the map")
	await _close_all()


## The Cradle's answer (systems/bloom.gd) comes by itself too. Begun under the map, it left the map's camera on.
func test_the_cradles_answer_waits_for_the_map() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	var bloom: Bloom = _world.get_node_or_null("Bloom") as Bloom
	assert_not_null(bloom)
	if bloom == null:
		return
	assert_false(bloom._busy_story(), "with nothing on screen it may come")
	so.layers.open_survey()
	await get_tree().physics_frame
	assert_true(so.layers.survey.is_open, "the map is open")
	assert_true(bloom._busy_story(), "it does not start under the map")
	await _close_all()
	assert_false(bloom._busy_story(), "and may come once the map is shut")


func test_a_beat_waits_for_the_rocket_list() -> void:
	await _close_all()
	var so: SliceOrbit = _so()
	if so.sites == null or so.sites.picker == null:
		pass_test("no rocket list on this globe")
		return
	var cc: CoreCharge = _world.get("core_charge")
	so.sites.open_rocket()
	await get_tree().physics_frame
	assert_true(so.sites.picker.is_open, "the rocket's list is open")
	assert_false(bool(cc.call("_quiet")), "a Bloom Core beat does not start under the rocket's list")
	await _close_all()


func test_a_beat_waits_for_junos_pages() -> void:
	await _close_all()
	var cc: CoreCharge = _world.get("core_charge")
	var hub: JunoHub = JunoHub.of(_world)
	for id: String in ["goals", "robots"]:
		assert_true(hub.open(id), id)
		await get_tree().physics_frame
		assert_false(bool(cc.call("_quiet")), "a Bloom Core beat does not start under the %s page" % id)
		assert_true(StoryScene.juno_open(_world))
		hub.close()
		for k: int in 4:
			await get_tree().physics_frame
		assert_true(bool(cc.call("_quiet")), "and may play once it is closed")

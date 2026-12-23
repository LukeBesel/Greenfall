extends GutTest
## [rime-finish] Rime's 100% moment (planet/planets/rime/rime_finish.gd): the finish contract.
## It ends once, hands the camera and the film group back, can be skipped, freed and replayed,
## and works with no Lumi and no base.

const RimeFinish := preload("res://planet/planets/rime/rime_finish.gd")
const RimeHooks := preload("res://planet/planets/rime/hooks.gd")

var _world: Node3D
var _cam: Camera3D
var _count: int = 0


func before_each() -> void:
	_world = Node3D.new()
	add_child_autofree(_world)
	_cam = Camera3D.new()
	_world.add_child(_cam)
	_cam.current = true
	_count = 0
	Engine.time_scale = 1.0


func after_each() -> void:
	Engine.time_scale = 1.0


func _play(ctx: Dictionary = {}) -> Node:
	var n: Node = RimeHooks.finish(_world, ctx)
	if n:
		n.connect("finished", func() -> void: _count += 1)
	return n


func test_numbers_are_in_data_and_sane() -> void:
	var c: Dictionary = RimeFinish.config()
	assert_false(c.is_empty(), "data/planets/rime/finish.json loads")
	var total: float = float(c.get("total_s", 0.0))
	assert_between(total, 25.0, 40.0, "the moment is 25-40 s")
	for key: String in ["crack_to_s", "open_to_s", "glow_to_s", "aurora_to_s", "line_2_s"]:
		assert_lt(float(c.get(key, 99.0)), total, "%s is inside the moment" % key)
	assert_lt(float(c.get("line_1_s", 0.0)), float(c.get("line_2_s", 0.0)), "WREN's lines in order")
	assert_eq(RimeFinish.LINES.size(), 2, "two WREN lines at most")


func test_hook_returns_a_node_with_finished() -> void:
	var n: Node = _play()
	assert_not_null(n)
	assert_true(n.has_signal("finished"))
	assert_true(n.is_in_group(StoryScene.FILMS) or get_tree().get_nodes_in_group(StoryScene.FILMS).size() == 1, "a film owns the screen")
	n.free()
	assert_eq(get_tree().get_nodes_in_group(StoryScene.FILMS).size(), 0)


func test_skip_ends_once_and_hands_back() -> void:
	var n: Node = _play({"lumi": null, "site": null})
	await wait_seconds(0.3)
	assert_ne(get_viewport().get_camera_3d(), _cam, "the film has the camera")
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_seconds(2.5)
	assert_eq(_count, 1, "finished came exactly once")
	assert_true(bool(n.get("done")))
	assert_eq(get_viewport().get_camera_3d(), _cam, "the play camera is back")
	assert_eq(get_tree().get_nodes_in_group(StoryScene.FILMS).size(), 0, "no film left")
	await wait_seconds(0.5)
	assert_eq(_count, 1, "and never again")


func test_freed_midway_hands_back_and_replays() -> void:
	var n: Node = _play()
	await wait_seconds(0.3)
	n.free()
	assert_eq(_count, 0, "a moment cut off does not claim it finished")
	assert_eq(get_viewport().get_camera_3d(), _cam, "the play camera is back")
	assert_eq(get_tree().get_nodes_in_group(StoryScene.FILMS).size(), 0)
	var again: Node = _play()
	assert_not_null(again, "it plays again")
	var third: Node = _play()
	await wait_seconds(0.2)
	assert_false(is_instance_valid(again), "a new play replaces the old one")
	assert_eq(get_tree().get_nodes_in_group("rime_finish").size(), 1)
	third.free()


func test_site_far_away_or_odd_is_tolerated() -> void:
	var site := Node3D.new()
	_world.add_child(site)
	site.position = Vector3(20, 0, 0)
	var n: Node = _play({"lumi": _cam, "site": site, "planet": "rime", "index": 3})
	await wait_seconds(0.2)
	assert_not_null(n)
	n.free()
	n = _play({"site": 5, "lumi": "nobody"})
	await wait_seconds(0.2)
	assert_not_null(n)
	n.free()


func test_finished_never_comes_before_play_returns() -> void:
	# The caller (HomewardDirector._play_finish) connects `finished` after the hook returns.
	var n: Node = RimeHooks.finish(_world, {"site": 0, "planet": "rime", "index": 3})
	assert_false(bool(n.get("done")), "still running when the hook hands it over")
	n.free()


func test_the_water_is_kept_and_comes_back_after_a_load() -> void:
	var had: Variant = GameState.flags.get(RimeFinish.SAVE_KEY)
	GameState.flags.erase(RimeFinish.SAVE_KEY)
	assert_null(RimeFinish.restore(_world), "nothing to bring back before the moment")
	var path: Array = []
	for k: int in 35:
		path.append_array([0.0, 0.0, float(k)])
	# As a save's JSON gives it back: numbers are floats.
	GameState.flags[RimeFinish.SAVE_KEY] = {"site": -1.0, "side": -1.0, "xf": [1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 4.0, 0.0, 2.0], "path": path}
	var n: Node = RimeFinish.restore(_world)
	assert_not_null(n)
	n.connect("finished", func() -> void: _count += 1)
	assert_true(bool(n.get("done")), "no film: the rest state")
	assert_eq(get_tree().get_nodes_in_group(StoryScene.FILMS).size(), 0, "it never takes the screen")
	assert_eq(get_viewport().get_camera_3d(), _cam)
	await wait_seconds(0.9)
	assert_not_null(n.get_node_or_null("Lead"), "the open water is there")
	assert_not_null(n.get_node_or_null("Aurora0"), "and the curtains")
	var rim: StaticBody3D = n.get_node_or_null("Rim")
	assert_not_null(rim, "a rim keeps Lumi off the water")
	assert_eq(rim.collision_layer, PhysLayers.PROP, "solid for Lumi, not for the camera's arm")
	assert_gt(rim.get_child_count(), 6)
	assert_eq(_count, 0, "a restored lead never says finished")
	assert_null(RimeFinish.restore(_world), "one at a time")
	n.free()
	GameState.flags[RimeFinish.SAVE_KEY] = {"site": 0, "xf": "nonsense"}
	n = RimeFinish.restore(_world)
	await wait_seconds(0.9)
	assert_false(is_instance_valid(n) and not n.is_queued_for_deletion(), "a broken record is dropped quietly")
	if had == null:
		GameState.flags.erase(RimeFinish.SAVE_KEY)
	else:
		GameState.flags[RimeFinish.SAVE_KEY] = had


func test_playing_lays_the_rim_after_the_film() -> void:
	var n: Node = _play()
	await wait_seconds(0.3)
	assert_null(n.get_node_or_null("Rim"), "no wall in the picture while the ice is whole")
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_seconds(2.5)
	assert_eq(_count, 1)
	assert_not_null(n.get_node_or_null("Rim"))
	n.free()

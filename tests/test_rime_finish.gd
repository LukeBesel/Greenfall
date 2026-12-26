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
	var total: float = 0.0
	for sh: Dictionary in c.get("shots", []):
		total += float(sh["dur"])
	assert_between(total, 30.0, 49.0, "the film is at most 50 s, its first fade included")
	assert_lte(RimeFinish.LINES.size(), 3)
	var last: float = -9.0
	for n: int in RimeFinish.LINES.size():
		var at: float = float(c.get("line_%d_s" % (n + 1), 99.0))
		assert_gt(at, last + 4.0, "WREN's lines in order, with time to read")
		assert_lt(at, total - 4.0)
		last = at
	for k: String in c["tracks"]:
		for key: Array in c["tracks"][k]:
			assert_lte(float(key[0]), total, "track %s ends inside the film" % k)
	for e: Array in c["sounds"]:
		assert_lt(float(e[0]), total)


func test_before_and_after_are_one_camera_and_two_worlds() -> void:
	var c: Dictionary = RimeFinish.config()
	var shots: Array = c["shots"]
	var first: Dictionary = shots[0]
	var last: Dictionary = shots[shots.size() - 1]
	assert_false(bool(first["after"]))
	assert_true(bool(last["after"]))
	assert_eq(first["cam"]["to"], last["cam"]["from"], "the last picture starts where the first one stood")
	assert_eq(first["cam"]["look_to"], last["cam"]["look"])
	for k: String in ["wake", "clear", "front", "open", "life", "aurora"]:
		assert_eq(RimeFinish.track(c["tracks"][k], float(first["dur"])), 0.0, "%s: nothing has changed in the first picture" % k)
		assert_gt(RimeFinish.track(c["tracks"][k], 48.0), 0.9, "%s: all of it has in the last" % k)


func _wait_for(n: Node, prop: String, s: float = 40.0) -> void:
	var t0: int = Time.get_ticks_msec()
	while is_instance_valid(n) and not bool(n.get(prop)) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame


func test_it_plays_through_every_shot_and_hands_back() -> void:
	var n: Node = _play()
	await _wait_for(n, "_rolling")
	assert_true(bool(n.get("_rolling")), "the set was built and the film runs")
	assert_true(get_viewport().disable_3d, "the world is not drawn behind the set")
	var film: Node = n.get("_set")
	assert_not_null(film)
	var at: float = 0.0
	for sh: Dictionary in RimeFinish.config()["shots"]:
		n.set("_t", at + float(sh["dur"]) * 0.5)
		await wait_physics_frames(3)
		assert_eq(bool(film.get("after")), bool(sh["after"]), "%s: the base's state" % sh["id"])
		at += float(sh["dur"])
	n.set("_t", at - 0.05)
	await wait_seconds(2.5)
	assert_eq(_count, 1, "finished came exactly once")
	assert_false(get_viewport().disable_3d, "the world is drawn again")
	assert_eq(get_viewport().get_camera_3d(), _cam)
	assert_null(n.get("_set"), "the set is gone")
	assert_true((n as Node3D).visible, "the open water is in the world")
	assert_not_null(n.get_node_or_null("Lead"))
	n.free()


func test_freed_while_the_set_is_shown() -> void:
	var n: Node = _play()
	await _wait_for(n, "_rolling")
	n.free()
	await wait_physics_frames(2)
	assert_false(get_viewport().disable_3d, "the world is drawn again")
	assert_eq(get_viewport().get_camera_3d(), _cam)
	assert_eq(get_tree().get_nodes_in_group(StoryScene.FILMS).size(), 0)
	assert_eq(_count, 0)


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


# --- Round 3: one stretch of water, a clean start, sounds, dusk ----------------------------------

func _plain() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(900.0, 1.0, 900.0)
	cs.shape = box
	cs.position = Vector3(0, -0.5, 0)
	body.add_child(cs)
	_world.add_child(body)


func _bump(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	_world.add_child(body)
	body.position = at + Vector3(0, size.y * 0.5, 0)


func _assert_one_stretch(n: Node, what: String, max_float: float = 0.4) -> void:
	var lc: Dictionary = n.call("lead_check")
	assert_gt(int(lc["n"]), 200, "%s: the ground under the lead was sampled" % what)
	assert_lte(float(lc["over"]), 0.0, "%s: no ground stands above the water anywhere in the lead (%.2f m)" % [what, float(lc["over"])])
	assert_lte(float(lc["float"]), max_float, "%s: the water lies on the ice, not on a bank (%.2f m)" % [what, float(lc["float"])])
	assert_between(float(lc["len"]), 18.0, 34.0, "%s: a lead of 18 to 34 m" % what)


func test_the_lead_is_one_stretch_of_water_at_every_base_design() -> void:
	# The base designs of this branch (rime_site.gd SITES), each on the level ice the globe has
	# round a camp: drifts and pressure ridges up to some metres high stand inside the camp's ring.
	for id: String in ["hub_camp", "hub_springs", "hub_derrick", "hub_lake", "hub_borehole"]:
		before_each()
		_plain()
		var root := Node3D.new()
		_world.add_child(root)
		var site: RimeHubSite = RimeHubSite.place(id, root, 1, 1.0, {})
		var lumi := Node3D.new()
		_world.add_child(lumi)
		lumi.position = Vector3(3, 0.4, 14)
		await wait_physics_frames(3)
		var n: Node = _play({"lumi": lumi, "site": site, "planet": "rime", "index": 3})
		await wait_physics_frames(2)
		_assert_one_stretch(n, id)
		n.free()
		_world.free()
	_world = Node3D.new()
	add_child_autofree(_world)


func test_a_drift_across_the_line_never_cuts_the_water() -> void:
	# No base: the lead starts by Lumi. Banks lie across most directions, some only part of the way.
	_plain()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in 26:
		var ang: float = rng.randf() * TAU
		var d: float = rng.randf_range(9.0, 38.0)
		_bump(Vector3(sin(ang) * d, 0, cos(ang) * d), Vector3(rng.randf_range(3.0, 9.0), rng.randf_range(0.5, 1.6), rng.randf_range(3.0, 9.0)))
	var lumi := Node3D.new()
	_world.add_child(lumi)
	lumi.position = Vector3(0, 0.4, 0)
	await wait_physics_frames(3)
	var n: Node = _play({"lumi": lumi})
	await wait_physics_frames(2)
	_assert_one_stretch(n, "among banks", 0.36)
	n.free()


func test_the_rim_covers_the_open_water_from_end_to_end() -> void:
	_plain()
	await wait_physics_frames(2)
	var n: Node = _play()
	await wait_seconds(0.3)
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_seconds(2.5)
	var rim: StaticBody3D = n.get_node_or_null("Rim")
	assert_not_null(rim)
	var holes: int = 0
	var checked: int = 0
	var s: float = 0.0
	while s <= float(n.get("_len")):
		var hw: float = float(n.call("_half_width", s))
		if hw > 0.5:
			var c: Vector3 = n.call("_path_at", s)
			for off: float in [-0.95, 0.0, 0.95]:
				checked += 1
				var p := Vector3(c.x + hw * off, c.y + 0.3, s)
				var inside: bool = false
				for cs: CollisionShape3D in rim.get_children():
					var l: Vector3 = cs.transform.affine_inverse() * p
					var half: Vector3 = (cs.shape as BoxShape3D).size * 0.5
					if absf(l.x) <= half.x and absf(l.y) <= half.y and absf(l.z) <= half.z:
						inside = true
						break
				if not inside:
					holes += 1
		s += 0.5
	assert_gt(checked, 60)
	assert_eq(holes, 0, "no gap in the rim over open water")
	n.free()


func test_it_waits_for_an_arrival_card_to_clear() -> void:
	var card := WorldBanner.new()
	_world.add_child(card)
	var n: Node = _play()
	assert_false(bool(n.get("done")))
	await wait_seconds(0.4)
	assert_eq(get_tree().get_nodes_in_group(StoryScene.FILMS).size(), 0, "no film while the card is up")
	assert_eq(get_viewport().get_camera_3d(), _cam, "the play camera stays")
	assert_eq(_count, 0)
	card.free()
	await wait_seconds(1.3)
	assert_eq(get_tree().get_nodes_in_group(StoryScene.FILMS).size(), 1, "the film starts once the screen is clear")
	n.free()
	assert_eq(_count, 0)


class MapWorld extends Node3D:
	var launching := false
	var orbit: SliceOrbit


class MapOrbit extends SliceOrbit:
	var over := true

	func overlay_open() -> bool:
		return over

	func set_input(_on: bool) -> void:
		pass


## M or the rocket's list while the film waits for WREN's lines: it began over the map, took the map's camera
## for Lumi's, and gave that back at the end.
func test_it_never_begins_over_the_open_map() -> void:
	var world: MapWorld = add_child_autofree(MapWorld.new())
	world.orbit = autofree(MapOrbit.new())
	var story := HomewardDirector.new()
	story.name = "HomewardDirector"
	story.world = world
	story.set_process(false)
	world.add_child(story)
	var n: Node = RimeHooks.finish(world, {})
	await wait_seconds(0.3)
	assert_eq(get_tree().get_nodes_in_group(StoryScene.FILMS).size(), 0, "no film over the open map")
	n.set("_hold_t", 17.9)  # as long as it waits for a line
	await wait_seconds(0.5)
	assert_eq(get_tree().get_nodes_in_group(StoryScene.FILMS).size(), 0, "however long the map is open")
	assert_eq(get_viewport().get_camera_3d(), _cam)
	(world.orbit as MapOrbit).over = false
	await wait_seconds(1.3)
	assert_eq(get_tree().get_nodes_in_group(StoryScene.FILMS).size(), 1, "it starts once the map is closed")
	n.free()


func _tone() -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 8000
	w.data = PackedByteArray()
	w.data.resize(1600)
	return w


func test_recorded_sounds_are_used_when_there_and_not_needed_when_not() -> void:
	var names: Array[String] = ["ice_groan", "ice_crack", "lake_lap", "steam_breath", "aurora_shimmer"]
	var had: Dictionary = {}
	for nm: String in names:
		if Audio.has_sound(nm):
			had[nm] = Audio.streams_of(nm)
		Audio._sounds.erase(nm)
	# A build without them: the stand-ins, no lapping player, nothing breaks.
	var n: Node = _play()
	await wait_seconds(0.2)
	await _wait_for(n, "_rolling")
	n.set("_t", 20.0)
	await wait_seconds(0.2)
	assert_true((n.get("_cues") as Dictionary).has("lap"), "the cues ran")
	assert_null(n.get_node_or_null("Lap"), "no lapping without its recording")
	n.free()
	# With them (stubs): the lapping has its own player on the Ambience bus and is stopped with the node.
	var lap: AudioStreamWAV = _tone()
	for nm: String in names:
		Audio.override(nm, [lap if nm == "lake_lap" else _tone()])
	n = _play()
	await _wait_for(n, "_rolling")
	n.set("_t", 40.0)
	await wait_seconds(0.3)
	var player: AudioStreamPlayer = n.get_node_or_null("Lap")
	assert_not_null(player, "the lapping comes in with the water")
	if player:
		assert_eq(player.stream, lap)
		assert_eq(str(player.bus), "Ambience")
		assert_lt(player.volume_db, -16.0, "it fades in")
	for e: Array in RimeFinish.config()["sounds"]:
		assert_true((n.get("_cues") as Dictionary).has("%s@%s" % [str(e[1]), str(e[0])]), "cue %s ran" % str(e[1]))
	n.free()
	for nm: String in names:
		Audio._sounds.erase(nm)
		if had.has(nm):
			Audio.override(nm, had[nm])

extends GutTest
## [tw-finish] Tidewell at 100% (planet/planets/tidewell/finish_film.gd and its set finish_set.gd): the
## rules its table (finish.json) must keep, what the set shows at each second, and what the film must hand
## back: `finished` exactly once (played through, skipped, or with nothing to play in), never when the tree
## goes away under it, and the camera, the HUD and the picture as they were in every one of those cases.

const Film := preload("res://planet/planets/tidewell/finish_film.gd")
const FilmSet := preload("res://planet/planets/tidewell/finish_set.gd")

const WORLD_SRC := """
extends Node3D
var patch: Node3D
var hud: CanvasLayer
"""

var _world: Node3D
var _game_cam: Camera3D
var _count: int = 0
var _quality: int = 0


func before_each() -> void:
	_count = 0
	_quality = Settings.quality
	Settings.quality = Settings.Quality.LOW  # half the plants: the rules are the same
	var scr := GDScript.new()
	scr.source_code = WORLD_SRC
	scr.reload()
	_world = Node3D.new()
	_world.set_script(scr)
	add_child_autofree(_world)
	var lumi := Node3D.new()
	_world.add_child(lumi)
	_world.set("patch", lumi)
	var hud := CanvasLayer.new()
	_world.add_child(hud)
	_world.set("hud", hud)
	_game_cam = Camera3D.new()
	_world.add_child(_game_cam)
	_game_cam.current = true


func after_each() -> void:
	if Film.current != null and is_instance_valid(Film.current):
		Film.current.free()
	Film.current = null
	Engine.time_scale = 1.0
	Settings.quality = _quality


func _start() -> Node:
	var film: Node = Film.play(_world, {"planet": "tidewell", "index": 2, "lumi": _world.get("patch")})
	film.connect("finished", func() -> void: _count += 1)
	for i: int in 2000:
		var made: Node = film.get("film_set")
		if made != null and bool(made.get("ready_to_play")) and float(film.get("_t")) > 0.0:
			break
		await get_tree().process_frame
	return film


func _until_done(film: Node) -> void:
	for i: int in 6000:
		if not is_instance_valid(film) or film.is_queued_for_deletion():
			break
		await get_tree().process_frame


func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _given_back() -> void:
	assert_false(Film.playing)
	assert_false(StoryScene.busy(_world), "other story pictures may play")
	assert_eq(get_viewport().get_camera_3d(), _game_cam, "the game's camera is back")
	assert_true((_world.get("hud") as CanvasLayer).visible, "the HUD is back")
	assert_false(get_viewport().disable_3d, "the game's world is drawn again")
	assert_false(Subtitles.film_holds_toasts, "toasts are let through again")


# --- The table ------------------------------------------------------------------------------------

func test_the_film_fits_in_the_callers_minute() -> void:
	var d: Dictionary = Film.data()
	assert_false(d.is_empty(), "finish.json is read")
	assert_between(float(d["total_s"]), 30.0, 50.0, "at most 50 s")
	assert_lt(float(d["total_s"]) + Film.BUSY_WAIT_S + 4.0, 60.0, "over before the caller's 60 s, even after its longest wait")


func test_shots_run_in_order_and_the_second_does_not_move_the_camera() -> void:
	var shots: Array = Film.data()["shots"]
	assert_eq(shots.map(func(s: Array) -> String: return str(s[0])), ["before", "tide", "reef", "giants", "lights", "watch"])
	assert_eq(float(shots[0][1]), 0.0)
	for i: int in range(1, shots.size()):
		assert_gt(float(shots[i][1]), float(shots[i - 1][1]) + 5.0, "time to look at %s" % str(shots[i - 1][0]))
	assert_eq(shots[0][3], shots[1][2], "the tide comes in under the very same view")
	assert_eq(shots[0][5], shots[1][4])
	assert_lt(FilmSet._v3(shots[0][2]).distance_to(FilmSet._v3(shots[1][3])), 1.0, "and it all but stands still")
	assert_eq(FilmSet.shot_at(shots, 0.0), 0)
	assert_eq(FilmSet.shot_at(shots, 1000.0), shots.size() - 1)


func test_every_beat_falls_in_the_shot_that_shows_it() -> void:
	var d: Dictionary = Film.data()
	var shots: Array = d["shots"]
	var at := func(s: float) -> String: return str(shots[FilmSet.shot_at(shots, s)][0])
	assert_eq(at.call(float(d["tide"]["from_s"])), "tide")
	assert_eq(at.call(float(d["tide"]["reach_s"])), "tide")
	assert_eq(at.call(float(d["grow"]["to_s"])), "tide", "the mangroves are grown before the cut")
	assert_eq(at.call(float(d["wake"]["at_s"])), "reef", "the reef is grey first, then wakes")
	assert_gt(float(d["wake"]["at_s"]), float(shots[2][1]) + 1.0)
	assert_eq(at.call(float(d["longback"]["at_s"]) + float(d["longback"]["for_s"]) * 0.5), "giants")
	for l: Array in d["lights"]["far"]:
		assert_eq(at.call(float(l[3])), "lights", "each far light comes on where it is seen")
	assert_eq(int(d["lights"]["far"][0][4]), 1, "the lighthouse calls first")


func test_each_sound_plays_with_its_picture() -> void:
	var d: Dictionary = Film.data()
	var cues: Dictionary = {}
	for c: Array in d["sound"]["cues"]:
		if not cues.has(str(c[1])):
			cues[str(c[1])] = float(c[0])
		assert_true(Audio.has_sound(str(c[1])), str(c[1]))
		assert_lt(float(c[0]) + (Audio.streams_of(str(c[1]))[0] as AudioStream).get_length(), float(d["total_s"]), "%s is over with the film" % str(c[1]))
	assert_almost_eq(float(cues["tidewell_tide"]), float(d["tide"]["from_s"]), 0.05, "the wave is heard as the line sets out")
	assert_between(float(d["wake"]["at_s"]) - float(cues["tidewell_reef"]), 0.0, 1.0)
	assert_almost_eq(float(cues["tidewell_lamps"]), float(d["lights"]["far"][0][3]), 0.05, "the first note is the lighthouse")
	assert_lt(float(cues["tidewell_bell"]), float(cues["tidewell_lamps"]), "the bell, then the lights")


func test_the_tide_only_comes_in() -> void:
	var cfg: Dictionary = Film.data()["tide"]
	var prev: float = -INF
	for i: int in 100:
		var z: float = FilmSet.front_at(cfg, i * 0.5)
		assert_true(z >= prev, "the line never goes back out (%.1f s)" % (i * 0.5))
		prev = z
	assert_eq(FilmSet.front_at(cfg, 0.0), float(cfg["from_z"]))
	assert_almost_eq(FilmSet.front_at(cfg, float(cfg["reach_s"])), float(cfg["reach_z"]), 0.01)


# --- The set --------------------------------------------------------------------------------------

func test_the_set_shows_each_second_by_itself() -> void:
	var s: FilmSet = FilmSet.new()
	add_child_autofree(s)
	await s.build(FilmSet.make_data(true))
	assert_true(s.ready_to_play)
	var trash := func() -> int: return s._junk.filter(func(j: Array) -> bool: return (j[0] as Node3D).visible).size()
	s.seek(3.0)
	var full: int = trash.call()
	assert_gt(full, 30, "the sea is full of trash")
	assert_true(s._sticks.visible, "the mangroves are sticks")
	s.seek(15.9)
	assert_eq(int(trash.call()), 0, "the tide took all of it")
	assert_false(s._sticks.visible)
	assert_eq(float(s._tree_mats[0].get_shader_parameter("leaf_k")), 1.0, "and they are in leaf")
	s.seek(28.0)
	assert_true(s._under.visible and not s._sea.visible, "under the surface")
	assert_true(s._whale.visible and s._turtle.visible)
	s.seek(38.8)
	assert_true(s._sea.visible and not s._under.visible)
	assert_false(s._whale.visible)
	for i: int in s._lamps.size():
		assert_eq(s._glints.get_instance_color(i).a, 1.0, "every light has answered (%d)" % i)
	s.seek(3.0)
	assert_eq(int(trash.call()), full, "and back again: nothing is remembered")


func test_the_cameras_stand_clear_of_the_ground() -> void:
	var nz := FastNoiseLite.new()
	nz.seed = 5
	nz.frequency = 0.045
	nz.fractal_octaves = 3
	for s: Array in Film.data()["shots"]:
		for k: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var p: Vector3 = FilmSet._v3(s[2]).lerp(FilmSet._v3(s[3]), k)
			assert_gt(p.y, float(FilmSet.bed(p.x, p.z, nz)[0]) + 0.4, "%s at %.2f" % [str(s[0]), k])


# --- What it hands back ---------------------------------------------------------------------------

func test_played_through_it_finishes_once_and_gives_everything_back() -> void:
	var film: Node = await _start()
	assert_eq(str(film.get("stage")), "film", "it starts by itself after its preparation")
	assert_true(Film.playing)
	assert_true(StoryScene.busy(_world), "other story pictures wait while it plays")
	assert_true(get_viewport().disable_3d, "the world behind is not drawn")
	assert_false((_world.get("hud") as CanvasLayer).visible, "the HUD is away")
	assert_eq(_count, 0)
	Engine.time_scale = 12.0
	await _until_done(film)
	Engine.time_scale = 1.0
	assert_eq(_count, 1, "finished, once")
	_given_back()


func test_skipped_it_finishes_once_and_gives_everything_back() -> void:
	var film: Node = await _start()
	_press("ui_cancel")
	Engine.time_scale = 8.0
	await _until_done(film)
	Engine.time_scale = 1.0
	assert_eq(_count, 1, "Esc / B ends it")
	_given_back()


func test_paused_it_holds_its_picture() -> void:
	var film: Node = await _start()
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await get_tree().process_frame
	await get_tree().process_frame
	var held: float = float(film.get("_t"))
	assert_eq(Engine.time_scale, 0.0, "Space holds the film")
	for i: int in 5:
		await get_tree().process_frame
	assert_eq(float(film.get("_t")), held)
	_press("ui_cancel")
	await _until_done(film)
	assert_eq(Engine.time_scale, 1.0, "the clock runs again after a skip")
	assert_eq(_count, 1)


func test_the_tree_going_away_mid_film_restores_and_does_not_finish() -> void:
	var film: Node = await _start()
	film.free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_count, 0, "a quit midway is not a film seen: the caller plays it again")
	assert_null(Film.current)
	_given_back()


func test_freed_while_it_prepares_it_takes_nothing() -> void:
	var film: Node = Film.play(_world, {})
	film.connect("finished", func() -> void: _count += 1)
	film.free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_count, 0)
	_given_back()


func test_freed_while_the_set_is_going_up() -> void:
	var film: Node = Film.play(_world, {})
	for i: int in 2000:
		if film.get("film_set") != null:
			break
		await get_tree().process_frame
	await get_tree().process_frame
	film.free()
	await get_tree().process_frame
	await get_tree().process_frame
	_given_back()


func test_with_nothing_to_play_in_it_still_finishes_once() -> void:
	var film: Node = Film.play(null, {})
	assert_not_null(film, "the caller always gets a node")
	film.connect("finished", func() -> void: _count += 1)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_count, 1)
	assert_false(Film.playing)


func test_a_second_call_gets_the_film_already_playing() -> void:
	var film: Node = Film.play(_world, {})
	assert_eq(Film.play(_world, {}), film, "one film at a time")


## A dip is read off the clock: dark on the cut, clear soon after it, whatever frames fell in between.
func test_the_dips_open_again() -> void:
	var film: GDScript = load("res://planet/planets/tidewell/finish_film.gd")
	var d: Dictionary = film.call("data")
	for s: Array in d["shots"]:
		if not str(s[0]) in (d["dips"] as Array):
			continue
		var at: float = float(s[1])
		assert_almost_eq(float(film.call("dip_at", d, at)), 1.0, 0.01, "%s: dark on the cut" % s[0])
		assert_almost_eq(float(film.call("dip_at", d, at + 0.6)), 0.0, 0.01, "%s: open after it" % s[0])
		assert_almost_eq(float(film.call("dip_at", d, at - 0.6)), 0.0, 0.01, "%s: open before it" % s[0])

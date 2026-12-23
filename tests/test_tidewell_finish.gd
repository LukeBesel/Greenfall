extends GutTest
## [tw-finish] Tidewell at 100% (planet/planets/tidewell/finish_film.gd): the rules its table
## (planet/planets/tidewell/finish.json) must keep, and what it must hand back: `finished` exactly
## once (played through, skipped, or with nothing to play in), never when the tree goes away under
## it, and the camera, the HUD and the controls as they were in every one of those cases.

const Film := preload("res://planet/planets/tidewell/finish_film.gd")

const WORLD_SRC := """
extends Node3D
var patch: Node3D
var hud: CanvasLayer
"""

var _world: Node3D
var _game_cam: Camera3D
var _count: int = 0


func before_each() -> void:
	_count = 0
	var scr := GDScript.new()
	scr.source_code = WORLD_SRC
	scr.reload()
	_world = Node3D.new()
	_world.set_script(scr)
	add_child_autofree(_world)
	var lumi := Node3D.new()
	lumi.name = "Patch"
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


func _start() -> Node:
	var film: Node = Film.play(_world, {"planet": "tidewell", "index": 2, "lumi": _world.get("patch")})
	film.connect("finished", func() -> void: _count += 1)
	for i: int in 240:
		if str(film.get("stage")) != "prep":
			break
		await get_tree().process_frame
	return film


## Film seconds, in steps (the film's own _process, so nothing waits on the clock).
func _run(film: Node, seconds: float) -> void:
	var left: float = seconds
	while left > 0.0 and is_instance_valid(film) and str(film.get("stage")) == "film":
		film.call("_process", minf(0.25, left))
		left -= 0.25


func _sea(r: float = 48.0) -> MeshInstance3D:
	var site := Node3D.new()
	var scr := GDScript.new()
	scr.source_code = "extends Node3D\nvar radius: float = %f\n" % r
	scr.reload()
	site.set_script(scr)
	_world.add_child(site)
	var sea := MeshInstance3D.new()
	sea.name = "SiteSea"
	var pm := PlaneMesh.new()
	pm.size = Vector2(r * 2.0, r * 2.0)
	sea.mesh = pm
	site.add_child(sea)
	return sea


# --- The table ------------------------------------------------------------------------------------

func test_the_film_is_25_to_40_seconds_and_well_inside_the_callers_minute() -> void:
	var d: Dictionary = Film.data()
	assert_false(d.is_empty(), "planet/planets/tidewell/finish.json is read")
	assert_between(float(d["total_s"]), 25.0, 40.0, "about 25-40 s")
	assert_lt(float(d["total_s"]) + Film.BUSY_WAIT_S + 2.0, 60.0, "over before the caller's 60 s, even after its longest wait")


func test_shots_run_in_order_and_none_is_shorter_than_three_seconds() -> void:
	var shots: Array = Film.data()["shots"]
	assert_eq(float(shots[0][1]), 0.0, "the first shot starts the film")
	for i: int in range(1, shots.size()):
		assert_gt(float(shots[i][1]), float(shots[i - 1][1]) + 3.0, "no shot shorter than three seconds: %s" % str(shots[i - 1][0]))
	assert_gt(float(Film.data()["total_s"]) - float(shots[-1][1]), 3.0, "nor the last one")
	assert_eq(Film.shot_at(shots, 0.0), 0)
	assert_eq(Film.shot_at(shots, float(Film.data()["total_s"])), shots.size() - 1)
	var ids: Array = shots.map(func(s: Array) -> String: return str(s[0]))
	assert_eq(ids, ["lift", "tide", "reef", "lights", "watch"], "from Lumi, over the water, the reef, the lights, back to Lumi")
	for s: Array in shots:
		for v: Array in [s[2], s[3]]:
			assert_gt(float(v[1]), 1.0, "the camera stays over the water: %s" % str(s[0]))


func test_every_beat_falls_in_the_shot_that_shows_it() -> void:
	var d: Dictionary = Film.data()
	var shots: Array = d["shots"]
	var at := func(t: float) -> String: return str(shots[Film.shot_at(shots, t)][0])
	assert_eq(at.call(float(d["tide"]["from_s"])), "tide", "the line starts in the wide shot")
	assert_eq(at.call(float(d["tide"]["reach_s"])), "tide", "and reaches Lumi in it")
	assert_lte(float(d["reef"]["at_s"]), float(shots[2][1]), "the reef is alight when its shot opens")
	assert_gte(float(d["reef"]["at_s"]), float(d["tide"]["reach_s"]), "after the tide has passed Lumi")
	assert_eq(at.call(float(d["fish"]["at_s"]) + float(d["fish"]["in_s"])), "reef", "fish in the reef shot")
	assert_eq(at.call(float(d["bell"]["at_s"])), "lights", "the bell in the lights shot")
	assert_gt(float(d["lights"]["at_s"]), float(d["bell"]["at_s"]), "the bell, then the lights")
	var last_on: float = float(d["lights"]["at_s"]) + float(d["lights"]["count"]) * float(d["lights"]["every_s"]) + float(d["lights"]["up_s"])
	assert_lt(last_on, float(d["total_s"]) - 1.0, "every far light is on before the film ends")
	assert_lte(int(d["lights"]["count_low"]) * 2, int(d["lights"]["count"]), "Low has half the far lights or fewer")
	assert_lt(int(d["fish"]["schools_low"]), int(d["fish"]["schools"]), "and fewer schools")
	assert_lte(int(d["fish"]["schools"]), 4, "the shader holds four schools")
	assert_between(float(d["sky"]["hour_from"]), 0.6, 0.75, "a low sun")
	assert_between(float(d["sky"]["hour_to"]), float(d["sky"]["hour_from"]), 0.718, "into dusk, not night (the aurora is up by 0.72)")


func test_the_tide_only_comes_in() -> void:
	var cfg: Dictionary = Film.data()["tide"]
	var prev: float = INF
	for i: int in 69:
		var f: float = Film.front_at(cfg, 48.0, i * 0.5)
		assert_lte(f, prev, "the line never goes back out (%.1f s)" % (i * 0.5))
		prev = f
	assert_gt(Film.front_at(cfg, 48.0, 0.0), 48.0, "past the water's edge while the film opens")
	assert_almost_eq(Film.front_at(cfg, 48.0, float(cfg["reach_s"])), 0.0, 0.01, "at Lumi at reach_s")
	assert_lt(Film.front_at(cfg, 48.0, float(Film.data()["shots"][3][1])), -96.0, "through all of a 48 m base's water before the lights shot looks back")


func test_it_looks_where_the_water_is() -> void:
	var open: Array = Film.pick_seaward(Vector2(30, 0), 48.0, Vector2.ZERO)
	assert_gt((open[0] as Vector2).dot(Vector2(-1, 0)), -0.5, "from the rim, not straight back across the base")
	assert_gt(float(open[1]), 30.0, "and with water in front")
	var faced: Array = Film.pick_seaward(Vector2.ZERO, 48.0, Vector2(0, 1))
	assert_gt((faced[0] as Vector2).dot(Vector2(0, 1)), 0.9, "from the middle every way is as long: where Lumi looks")
	var walled: Array = Film.pick_seaward(Vector2.ZERO, 48.0, Vector2(0, 1), func(u: Vector2) -> float: return 3.0 if u.y > 0.2 else 1e6)
	assert_lt((walled[0] as Vector2).y, 0.3, "not into a wall in front of him")
	assert_almost_eq(float(faced[1]), 48.0, 0.5)


# --- What it hands back ---------------------------------------------------------------------------

func test_played_through_it_finishes_once_and_gives_everything_back() -> void:
	var film: Node = await _start()
	assert_eq(str(film.get("stage")), "film", "it starts by itself after its preparation")
	assert_true(Film.playing)
	assert_true(StoryScene.busy(_world), "other story pictures wait while it plays")
	assert_ne(get_viewport().get_camera_3d(), _game_cam, "the film has the camera")
	assert_false((_world.get("hud") as CanvasLayer).visible, "the HUD is away")
	assert_eq(_count, 0)
	assert_false(get_tree().paused, "the tree is never paused")
	_run(film, float(Film.data()["total_s"]) + 1.0)
	assert_eq(_count, 1, "finished, once")
	assert_eq(str(film.get("stage")), "after")
	assert_false(Film.playing)
	assert_false(StoryScene.busy(_world))
	assert_eq(get_viewport().get_camera_3d(), _game_cam, "the game's camera is back")
	assert_true((_world.get("hud") as CanvasLayer).visible, "the HUD is back")
	assert_false(Subtitles.film_holds_toasts, "toasts are let through again")
	film.call("_process", 1.0)
	film.call("skip")
	film.call("_end")
	assert_eq(_count, 1, "nothing makes it finish a second time")


func test_skipped_it_finishes_once_and_gives_everything_back() -> void:
	var film: Node = await _start()
	_run(film, 9.0)
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	film.call("_input", ev)
	assert_eq(_count, 1, "Esc / B ends it")
	assert_true(bool(film.get("skipped")))
	assert_eq(get_viewport().get_camera_3d(), _game_cam)
	assert_true((_world.get("hud") as CanvasLayer).visible)
	assert_false(Film.playing)
	assert_eq(Engine.time_scale, 1.0, "the clock runs")
	film.call("_input", ev)
	_run(film, 40.0)
	assert_eq(_count, 1, "a second press does nothing")


func test_a_skip_in_the_first_second_is_ignored_as_in_the_other_films() -> void:
	var film: Node = await _start()
	_run(film, 0.5)
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	film.call("_input", ev)
	assert_eq(_count, 0)
	assert_eq(str(film.get("stage")), "film")


func test_paused_and_skipped_the_clock_runs_again() -> void:
	var film: Node = await _start()
	_run(film, 3.0)
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	film.call("_input", space)
	assert_eq(Engine.time_scale, 0.0, "Space holds the film")
	film.call("skip")
	assert_eq(Engine.time_scale, 1.0)
	assert_eq(_count, 1)


func test_a_hud_that_was_hidden_stays_hidden() -> void:
	(_world.get("hud") as CanvasLayer).visible = false
	var film: Node = await _start()
	_run(film, 40.0)
	assert_eq(_count, 1)
	assert_false((_world.get("hud") as CanvasLayer).visible, "handed back as it was")


func test_the_tree_going_away_mid_film_restores_and_does_not_finish() -> void:
	var film: Node = await _start()
	_run(film, 12.0)
	assert_ne(get_viewport().get_camera_3d(), _game_cam)
	film.get_parent().remove_child(film)
	assert_eq(_count, 0, "a quit midway is not a film seen: the caller plays it again")
	assert_false(Film.playing)
	assert_false(Subtitles.film_holds_toasts)
	assert_true((_world.get("hud") as CanvasLayer).visible, "the HUD is back all the same")
	assert_true(_game_cam.current, "and the camera")
	film.free()


func test_freed_while_it_prepares_it_takes_nothing() -> void:
	var film: Node = Film.play(_world, {})
	film.connect("finished", func() -> void: _count += 1)
	await get_tree().process_frame
	film.free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_count, 0)
	assert_false(Film.playing)
	assert_eq(get_viewport().get_camera_3d(), _game_cam)
	assert_true((_world.get("hud") as CanvasLayer).visible)


func test_with_nothing_to_play_in_it_still_finishes_once() -> void:
	var film: Node = Film.play(null, {})
	assert_not_null(film, "the caller always gets a node")
	assert_true(film.has_signal("finished"))
	film.connect("finished", func() -> void: _count += 1)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_count, 1)
	assert_false(Film.playing)


func test_a_second_call_gets_the_film_already_playing() -> void:
	var film: Node = await _start()
	assert_eq(Film.play(_world, {}), film, "one film at a time")


func test_it_lies_on_the_bases_own_water_and_leaves_only_the_reefs_light() -> void:
	var sea: MeshInstance3D = _sea()
	var film: Node = await _start()
	var sheet: MeshInstance3D = film.get("_sheet")
	assert_not_null(sheet, "a sheet over the SiteSea")
	assert_eq(sheet.mesh, sea.mesh, "the sea's own mesh: it rides the same swell")
	var mat: ShaderMaterial = sheet.material_override
	assert_eq(float(mat.get_shader_parameter("radius")), 48.0)
	_run(film, 3.0)
	assert_almost_eq(float(mat.get_shader_parameter("film")), 1.0, 0.01, "the grey film lies on the water")
	assert_eq(float(mat.get_shader_parameter("reef")), 0.0)
	_run(film, 17.0)
	assert_gt(float(mat.get_shader_parameter("reef")), 0.9, "the reef is alight")
	assert_gt(float(mat.get_shader_parameter("fish_k")), 0.9, "the fish are back")
	assert_lt(float(mat.get_shader_parameter("front")), -48.0, "the line has passed")
	_run(film, 20.0)
	assert_eq(_count, 1)
	assert_eq(float(mat.get_shader_parameter("film")), 0.0, "no grey film after the film")
	assert_eq(float(mat.get_shader_parameter("line")), 0.0)
	assert_null(film.get("_cam"))
	assert_true(sea.visible, "the sea itself was never touched")


func test_low_quality_builds_less() -> void:
	var was: int = Settings.quality
	Settings.quality = Settings.Quality.LOW
	_sea()
	var film: Node = await _start()
	Settings.quality = was
	var d: Dictionary = Film.data()
	assert_eq((film.get("_glints") as MultiMeshInstance3D).multimesh.instance_count, int(d["lights"]["count_low"]))
	assert_null(film.get("_lamp"), "no extra light on Low")
	assert_eq((film.get("_schools") as Array).size(), int(d["fish"]["schools_low"]))
	assert_eq(float(((film.get("_sheet") as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("detail")), 0.0)
	_run(film, 40.0)
	assert_eq(_count, 1)

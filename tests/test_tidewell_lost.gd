extends GutTest
## The lost ferry (planet/planets/tidewell/lost_run.gd): its numbers against the card, its words, the
## bearings and the sounding line, what is saved, and older saves. The whole chapter is played by
## tools/tw_lost_preview.gd (--tw-lost).

const Run := preload("res://planet/planets/tidewell/lost_run.gd")
const Words := preload("res://planet/planets/tidewell/lost_words.gd")
const Props := preload("res://planet/planets/tidewell/lost_props.gd")
const Bell := preload("res://planet/planets/tidewell/lost_bell.gd")
const Lane := preload("res://planet/planets/tidewell/mail_lane.gd")

var _old: Array


## The mail round as far as the ferry asks it.
class Mail extends Node3D:
	var ready_: bool = false
	var lane: RefCounted
	var field_out: Node

	func steps_to(_id: String) -> int:
		return 1

	func boat_sea(_dir: Vector3) -> float:
		return lane.radius


## Lumi's controls and a screen over the picture, as StoryScene asks for them.
class World extends Node3D:
	var patch: Node3D
	var orbit: Orbit


class Lumi extends Node3D:
	var input := PlayerInput.new()


class Orbit extends Node:
	var screen: bool = false

	func any_screen_open() -> bool:
		return screen


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _route() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/planets/tidewell/route.json"))["objectives"]


func _run() -> Node3D:
	return autofree(Run.new())


## All of it open sea, with the crossing and the lookouts where the numbers have them.
func _at_sea() -> Node3D:
	var run := _run()
	var grid := SphereGrid.for_freq(24, GlobeSpec.HEX_M)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(Lane.WATER)
	var mail: Mail = autofree(Mail.new())
	mail.lane = Lane.new()
	mail.lane.setup(grid, cells, GlobeSpec.HEX_M * 24.0)
	run.mail = mail
	var posts: Array = (run.cfg["posts"] as Array).map(func(e: Dictionary) -> Dictionary: return {"at": e["near"], "moor": 0})
	run._state = {"posts": posts, "cross": run.cfg["cross"], "wreck": run.cfg["cross"], "casts": [], "up": []}
	return run


func test_the_card_counts_every_stage_in_order() -> void:
	var steps: Array = _route().filter(func(d: Dictionary) -> bool: return d.get("part", "") == "ferry")
	assert_eq(steps.map(func(d: Dictionary) -> String: return str(d["id"])), Run.FULL.keys())
	for d: Dictionary in steps:
		assert_eq(d["key"], d["id"])
		assert_eq(int(d["target"]), int(Run.FULL[d["id"]]), d["id"])
		assert_eq(d["trail"], "mail", d["id"])
	var ids: Array = _route().map(func(d: Dictionary) -> String: return str(d.get("id", "")))
	assert_eq(ids.find(Run.LOG_STEP), ids.find("tw_grove_quay") + 2, "it follows the walking forest and one base")
	assert_eq(ids.find(Run.HOME_STEP) - ids.find(Run.LOG_STEP), steps.size() - 1, "in one piece")


func test_the_stage_moves_on_with_the_counts() -> void:
	var run := _run()
	for key: String in Run.FULL:
		assert_eq(run.stage(), key)
		GameState.stats[key] = Run.FULL[key] - 1
		assert_eq(run.stage(), key, "not before all of it is done")
		GameState.stats[key] = Run.FULL[key]
	assert_eq(run.stage(), "")
	assert_false(run.active())


func test_an_older_save_that_heard_the_radio_skips_it() -> void:
	GameState.flags[Run.ANSWERED] = true
	var run := _run()
	run._ready()
	assert_eq(run.stage(), "", "before the card looks")
	assert_false(run.is_processing())


func test_a_save_in_the_middle_is_not_skipped() -> void:
	GameState.flags[Run.ANSWERED] = true
	GameState.flags[Run.STATE] = {"posts": []}
	var run := _run()
	run._ready()
	run._process(1.0)
	assert_eq(run.stage(), Run.LOG_STEP)


func test_a_sea_without_a_way_leaves_it_out() -> void:
	var run := _run()
	run.mail = autofree(Mail.new())
	run._process(1.0)
	assert_eq(run.stage(), "", "the mail has given up, so no boat comes")


func test_every_lookout_has_a_name_a_note_and_its_marks() -> void:
	var run := _run()
	assert_eq(run.count(), 3)
	for i: int in run.count():
		assert_ne(Words.post_name(i), "")
		assert_lt(Words.note(i).length(), 150, "the note fits its paper")
		assert_true(Run.FULL.has(Run.key_of(i)))
		for e: Array in run.cfg["posts"][i]["marks"]:
			var mark: Node3D = Props.sea_mark(e[0])
			assert_gt(mark.get_child_count(), 0, e[0])
			mark.free()


## What the notes say is where the marks stand: straight ahead, halfway, two fingers to the right.
func test_the_notes_tell_the_truth() -> void:
	var posts: Array = _run().cfg["posts"]
	assert_eq(float(posts[0]["marks"][0][1]), 0.0)
	assert_eq(float(posts[1]["marks"][0][1]), -float(posts[1]["marks"][1][1]))
	assert_eq(float(posts[2]["marks"][0][1]), 2.0 * float(_run().cfg["finger_deg"]))
	assert_true(posts[2]["fingers"])


## Flat lines would make a crossing hard to read.
func test_the_bearings_cross_well_on_the_chart() -> void:
	var run := _at_sea()
	var degs: Array = range(run.count()).map(func(i: int) -> float: return run.bearing(i))
	for i: int in degs.size():
		var from: Vector2 = run.chart_at(run._dir(run._state["posts"][i]["at"]))
		var on := Vector2(sin(deg_to_rad(degs[i])), cos(deg_to_rad(degs[i])))
		var to: Vector2 = run.chart_at(run._cross()) - from
		assert_almost_eq(on.angle_to(to), 0.0, 0.001, "the line meets the crossing")
		assert_lt(from.abs()[from.abs().max_axis_index()], float(run.cfg["half_m"]), "the lookout is on the chart")
		for k: int in i:
			var by: float = absf(fposmod(degs[i] - degs[k] + 90.0, 180.0) - 90.0)
			assert_gt(by, 30.0, "lines %d and %d" % [k, i])


func test_an_offset_goes_the_way_and_as_far_as_it_says() -> void:
	var run := _at_sea()
	for deg: float in [0.0, 90.0, 205.0]:
		var by: Vector2 = run.chart_at(run._off(run._cross(), deg, 80.0)) - run.chart_at(run._cross())
		assert_almost_eq(fposmod(rad_to_deg(atan2(by.x, by.y)), 360.0), deg, 8.0)
	assert_almost_eq(run._cross().angle_to(run._off(run._cross(), 205.0, 80.0)) * run.mail.lane.radius, 80.0, 0.1)


func test_the_sea_gets_shallower_toward_the_wreck() -> void:
	var run := _run()
	var last: int = 0
	for m: float in [0.0, 20.0, 50.0, 90.0, 140.0, 175.0]:
		var depth: int = run.depth_at(m)
		assert_gt(depth, last, "%d m off" % m)
		last = depth
	assert_eq(run.depth_at(0.0), int(run.cfg["top_m"]))
	assert_eq(run.depth_at(900.0), int(run.cfg["deep_m"]))
	assert_almost_eq(run._near(run.cfg["top_m"]), 1.0, 0.001)
	assert_almost_eq(run._near(run.cfg["deep_m"]), 0.0, 0.001)


func test_the_wreck_can_be_found_inside_the_ring() -> void:
	var cfg: Dictionary = _run().cfg
	assert_lt(float(cfg["drift_m"]) + float(cfg["find_m"]), float(cfg["ring_m"]))
	assert_gt(float(cfg["drift_m"]), float(cfg["find_m"]), "not under the crossing itself")


func test_the_marker_helps_after_some_casts() -> void:
	var run := _at_sea()
	assert_null(run._next_cast(), "he looks for himself first")
	for k: int in int(run.cfg["help_after"]):
		run._state["casts"].append([0.0, 1.0, 0.0, 30])
	assert_true(run._next_cast() is Vector3)


func test_the_state_survives_the_save_file() -> void:
	var run := _at_sea()
	run._state["casts"].append([0.6, -0.2, -0.7, 24])
	run._state["up"].append("bell")
	run._count(Run.RAISE_STEP, 1)
	var back: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags[Run.STATE]))
	assert_eq(int(back["casts"][0][3]), 24)
	assert_true((back["up"] as Array).has("bell"))
	assert_almost_eq(Run._dir(back["cross"]), run._cross(), Vector3.ONE * 0.0001)


## The bell's film with a HUD layer beside it: [world, film, hud].
func _bell_film() -> Array:
	var world := World.new()
	add_child_autofree(world)
	world.patch = Lumi.new()
	world.add_child(world.patch)
	world.orbit = Orbit.new()
	world.add_child(world.orbit)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var hud := CanvasLayer.new()
	hud.layer = 5
	world.add_child(hud)
	var frame := Node3D.new()
	world.add_child(frame)
	return [world, Bell.open(world, frame), hud]


## The dive stops the game, and a loop asked for in a pause never starts: he looked down into silence for minutes.
func test_the_sea_is_heard_under_the_water_glass() -> void:
	var dive: CanvasLayer = (load("res://planet/planets/tidewell/lost_dive.gd") as GDScript).new()
	dive.open(self, [])
	for i: int in 5:
		await get_tree().process_frame
	assert_eq(_seas(), 1, "one sea, and it is heard")
	dive.free()
	assert_false(get_tree().paused)
	await get_tree().process_frame
	assert_eq(_seas(), 0, "it stays down there")
	get_tree().paused = false


func _seas() -> int:
	var n: int = 0
	for p: Node in Audio.world_players(get_tree().root):
		if p.get("stream") == Audio.streams_of("tw_lost_under")[0] and bool(p.get("playing")) and not bool(p.get("stream_paused")):
			n += 1
	return n


func test_the_bell_film_keeps_the_controls_after_the_pause_menu() -> void:
	var made: Array = _bell_film()
	var world: World = made[0]
	var film: Node = made[1]
	StoryScene.set_input(world, true)  # what the closing menu does
	film._process(0.1)
	assert_false(world.patch.input.enabled, "Lumi doesn't walk off behind the film")
	var t: float = film._t
	world.orbit.screen = true
	film._process(0.5)
	assert_eq(film._t, t, "the film waits for a screen opened over it")


func test_the_bell_film_gives_all_back_before_the_list_opens() -> void:
	var made: Array = _bell_film()
	var world: World = made[0]
	var film: Node = made[1]
	var hud: CanvasLayer = made[2]
	assert_false(hud.visible)
	var seen: Array = []
	film.closed.connect(func() -> void:
		seen.append_array([hud.visible, world.patch.input.enabled, StoryScene.busy(world)])
		hud.visible = false  # the list's own hiding
		StoryScene.set_input(world, false))
	film._end()
	assert_eq(seen, [true, true, false], "HUD, controls and screen are free when the list opens")
	await wait_process_frames(3)
	assert_false(hud.visible, "and the freed film doesn't bring the HUD back over the paper")
	assert_false(world.patch.input.enabled)

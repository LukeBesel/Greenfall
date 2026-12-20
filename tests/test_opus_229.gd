extends GutTest
## O229 · A day-phase change during a region transition must not reset timed challenges.
## Timed challenges on this SHA: the running world event (WorldEvents active["left"], saved in
## GameState.flags["events"]["active"]), the event schedule (next_in, signal_wait), the cleaning
## streak (Streak: grace then drain) and the Requests board (Contracts; no deadline in auto mode).
## Day phase: SkyDirector time_of_day / spin (a hub hop lands under another local time; a planet
## arrival starts its own day; photo mode and the Core Charge film set the clock and put it back).
## 1. Coupling audit over the real sources. 2. The real WorldEvents node, resumed from a save with
## a real rain_shower event, driven through a transition: the sky's clock jumps (the flags the sky
## writes), a save + Continue in the middle, a fresh node on the far side.

class FakeField:
	extends RefCounted
	var layout: CityLayout = null


class FakeWorld:
	extends Node3D
	var launching := false
	var intro: Node = null
	var fleet: Node = null
	var wren: Node = null
	var objectives: Node = null
	var garden: Node = null
	var contracts: Node = null
	var sky_director: Node = null
	var field := FakeField.new()
	var patch: Node3D


const TIMED: Array[String] = ["res://systems/events.gd", "res://systems/streak.gd", "res://systems/contracts.gd", "res://systems/event_props.gd"]
const SKY_TOKENS: Array[String] = ["sky_director", "SkyDirector", "time_of_day", "daylight", "orbit_spin", "sky_turns", "OrbitDay", "is_night"]
const SKY_WRITERS: Array[String] = ["res://planet/sky_director.gd", "res://planet/orbit/orbit_day.gd", "res://ui/photo_mode.gd", "res://story/core_charge.gd"]
var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


func _src(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func test_timed_systems_never_read_the_sky_and_the_sky_never_writes_their_state() -> void:
	for path: String in TIMED:
		var s := _src(path)
		assert_gt(s.length(), 100, path)
		for tok: String in SKY_TOKENS:
			assert_eq(s.find(tok), -1, "%s reads %s" % [path, tok])
	var re := RegEx.create_from_string("GameState\\.(flags|stats)\\[\"([a-z_0-9]+)\"")
	var keys: Dictionary = {}
	for path: String in SKY_WRITERS:
		for m: RegExMatch in re.search_all(_src(path)):
			keys[m.get_string(2)] = path
	print("[o229] state keys the sky / films write: %s" % str(keys.keys()))
	for k: String in ["events", "contracts", "streak", "next_in", "signal_wait"]:
		assert_false(keys.has(k), "a sky writer touches " + k)
	# The streak and the event clock run on frame delta only.
	var ev := _src("res://systems/events.gd")
	assert_true(ev.contains("active[\"left\"] = float(active[\"left\"]) - delta"))
	assert_true(ev.contains("streak.tick(delta)"))


func _world() -> FakeWorld:
	var w := FakeWorld.new()
	w.patch = Node3D.new()
	w.add_child(w.patch)
	add_child_autofree(w)
	return w


func _events(w: FakeWorld) -> WorldEvents:
	var ev := WorldEvents.new()
	ev.world = w
	w.add_child(ev)
	ev.set_process(false)  # the test drives _process with a fixed step
	return ev


func _save_and_continue() -> void:
	var dir := OS.get_user_data_dir().path_join("o229")
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("slot.save")
	assert_true(SaveManager.write_dict(path, GameState.to_dict()))
	var d: Dictionary = SaveManager.read_dict(path)
	GameState.flags = (d.get("flags", {}) as Dictionary).duplicate(true)


## Jumps the clock the way a hop to the night side or a new planet's arrival does: the values the
## sky keeps in the save change, nothing else.
func _sky_jump(tod: float) -> void:
	GameState.flags["time_of_day"] = tod
	GameState.flags["orbit_spin"] = fposmod(float(GameState.flags.get("orbit_spin", 0.0)) + 2.7, TAU)
	GameState.flags["sky_turns_rime"] = float(GameState.flags.get("sky_turns_rime", 0.0)) + 0.43


func test_running_event_keeps_its_time_through_a_transition() -> void:
	var dt := 1.0 / 60.0
	GameState.stats["hexes_cleaned"] = 0  # no new event may start: only the running one is measured
	GameState.flags["time_of_day"] = 0.45
	GameState.flags["events"] = {"next_in": 400.0, "recent": [], "done": {}, "active": {"id": "rain_shower", "left": 90.0}}
	var w := _world()
	var ev := _events(w)
	ev._process(dt)  # first tick of play: resume_saved
	assert_eq(str(ev.active.get("id", "")), "rain_shower", "the saved event is back")
	var left0: float = float(ev.active["left"])
	assert_almost_eq(left0, 90.0 - dt, 1e-4)
	var trace: Array = []
	# 10 s before the transition, 6 s in flight (a hub hop: not `launching`), day phase jumps midway.
	for i: int in 600:
		ev._process(dt)
	trace.append(float(ev.active["left"]))
	for i: int in 360:
		if i == 180:
			_sky_jump(0.92)  # dusk at the destination
		ev._process(dt)
	trace.append(float(ev.active["left"]))
	assert_almost_eq(trace[1], left0 - 960 * dt, 1e-3, "the clock neither reset nor stopped across the day jump")
	# A planet transition: save on departure, a fresh scene (new node) under another day.
	var saved_left: float = float((GameState.flags["events"] as Dictionary)["active"]["left"])
	assert_almost_eq(saved_left, trace[1], 1e-6, "the save holds the time left")
	_save_and_continue()
	_sky_jump(0.05)  # the destination's own clock: night
	ev.queue_free()
	var w2 := _world()
	var ev2 := _events(w2)
	ev2._process(dt)
	assert_eq(str(ev2.active.get("id", "")), "rain_shower", "resumed on the far side")
	assert_almost_eq(float(ev2.active["left"]), saved_left - dt, 1e-4, "not reset to the full %d s" % 90)
	assert_eq(float((GameState.flags["events"] as Dictionary)["next_in"]), 400.0, "the schedule is untouched")
	# Run it out: it ends once, handled, and the next one is scheduled.
	var ended: Array = []
	ev2.event_ended.connect(func(id: String, ok: bool) -> void: ended.append([id, ok]))
	var guard := 0
	while not ev2.active.is_empty() and guard < 60 * 120:
		ev2._process(dt)
		guard += 1
	assert_eq(ended, [["rain_shower", true]])
	print("[o229] rain_shower: 90 s event, %.2f s left after 16 s incl. a day jump; saved %.2f s, resumed under another day with %.2f s; ended once after %.2f s more" % [trace[1], saved_left, saved_left - dt, guard * dt])


func test_schedule_and_streak_are_frame_time_only() -> void:
	var dt := 1.0 / 60.0
	GameState.stats["hexes_cleaned"] = 0
	GameState.flags["events"] = {"next_in": 400.0, "recent": [], "done": {}, "signal_wait": 100.0}
	var w := _world()
	var ev := _events(w)
	ev._process(dt)
	ev.streak.add_scoop(60.0)
	var p0: float = ev.streak.points
	for i: int in 120:
		if i == 60:
			_sky_jump(0.99)
		ev._process(dt)
	var st: Dictionary = GameState.flags["events"]
	assert_almost_eq(float(st["signal_wait"]), 100.0 - 121 * dt, 1e-3, "signal wait counts frame time through the jump")
	# The streak: grace 2.2 s, then it drains. 2 s in, it is still whole.
	assert_eq(ev.streak.points, p0, "streak untouched by the day jump inside its grace")
	print("[o229] streak %.0f points kept through a day jump; signal_wait %.3f" % [ev.streak.points, float(st["signal_wait"])])

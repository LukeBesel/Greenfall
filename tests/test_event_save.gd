extends GutTest
## [v15qa] A world event running when the game is saved comes back at load: the same event, the
## same place, the time it had left, with no new toast and no new random event (systems/events.gd).
## Before: the event was not in the save and its countdown stayed at 0, so every load of such a
## save started a new random event at once (6 of 18 loads in one home walk).


class FakeWorld extends Node3D:
	var field: HexField
	var patch: Node3D
	var launching: bool = false


var _flags: Dictionary
var _stats: Dictionary
var _toasts: Array = []


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.flags = {"has_baler": true, "has_signal_finder": true}
	GameState.stats = {"hexes_cleaned": 10}
	_toasts = []
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	GameState.flags = _flags
	GameState.stats = _stats


func _on_toast(text: String, _kind: String = "") -> void:
	_toasts.append(text)


func _world() -> FakeWorld:
	var w := FakeWorld.new()
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	w.field = HexField.new(3, 10.0, 5)
	w.field.generate(types, Vector2i(40, 50))
	w.field.bury_parts(Economy.read_json("res://data/parts.json") if FileAccess.file_exists("res://data/parts.json") else {})
	w.patch = Node3D.new()
	w.add_child(w.patch)
	add_child_autofree(w)
	return w


func _events(w: FakeWorld) -> WorldEvents:
	var ev := WorldEvents.new()
	ev.world = w
	w.add_child(ev)
	ev.set_process(false)  # the test steps it
	return ev


## What a quit and a Continue do to the state: through the save's JSON and back, a new director.
func _reload(w: FakeWorld, old: WorldEvents) -> WorldEvents:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	old.active = {}  # the old process is gone; nothing of it finishes the event
	old.queue_free()
	GameState.from_dict(d)
	return _events(w)


func test_a_shower_running_at_save_time_is_back_after_the_load() -> void:
	var w: FakeWorld = _world()
	var ev: WorldEvents = _events(w)
	ev._process(0.1)  # first tick of play: nothing saved, nothing starts
	assert_true(ev.active.is_empty())
	assert_true(ev.start("rain_shower", true), "a shower starts")
	var dur: float = float(ev.active["dur"])
	for i: int in 300:
		ev._process(0.1)  # 30 s of the event
	var left: float = float(ev.active["left"])
	assert_almost_eq(left, dur - 30.0, 0.5)
	var started: float = float(GameState.stats.get("ev_events_started", 0))
	_toasts = []
	var ev2: WorldEvents = _reload(w, ev)
	assert_true(ev2.active.is_empty(), "nothing runs before play starts")
	ev2._process(0.1)
	assert_eq(str(ev2.active.get("id", "")), "rain_shower", "the same event runs again")
	assert_almost_eq(float(ev2.active["left"]), left, 0.3, "with the time it had left")
	assert_eq(_toasts.size(), 0, "no new toast: %s" % str(_toasts))
	assert_eq(float(GameState.stats.get("ev_events_started", 0)), started, "not counted as a new event")
	# It runs out as it would have, and the next event waits the usual gap.
	for i: int in int(left * 10.0) + 50:
		ev2._process(0.1)
	assert_true(ev2.active.is_empty(), "the shower ends when its time is up")
	assert_false(WorldEvents.persist_state().has("active"), "an ended event is not in the save")
	assert_gte(float(WorldEvents.persist_state()["next_in"]), 200.0, "the next event waits the usual gap")


func test_a_load_never_starts_a_new_event_at_once() -> void:
	var w: FakeWorld = _world()
	var ev: WorldEvents = _events(w)
	ev._process(0.1)
	for id: String in ["rain_shower", "rare_part_signal"]:
		for k: int in 6:
			assert_true(ev.start(id, true), "%s starts" % id)
			ev._process(0.1)
			_toasts = []
			ev = _reload(w, ev)
			for i: int in 20:
				ev._process(0.1)
			assert_eq(str(ev.active.get("id", "")), id, "%s is still the event after load %d" % [id, k + 1])
			assert_eq(_toasts.size(), 0, "load %d of %s tells the player nothing new: %s" % [k + 1, id, str(_toasts)])
			ev.cancel()
			WorldEvents.persist_state()["next_in"] = 300.0


func test_a_signal_keeps_its_part_and_place() -> void:
	var w: FakeWorld = _world()
	if w.field.part_pos.is_empty():
		pass_test("no buried parts in the test field")
		return
	var ev: WorldEvents = _events(w)
	ev._process(0.1)
	assert_true(ev.start("rare_part_signal", true))
	var part: int = int(ev.active["part"])
	var pos: Vector3 = ev.active["pos"]
	ev._process(0.1)
	var ev2: WorldEvents = _reload(w, ev)
	ev2._process(0.1)
	assert_almost_eq(float(WorldEvents.persist_state().get("signal_wait", 0)), 1499.8, 0.01, "Continue keeps the active-time cooldown")
	assert_eq(int(ev2.active.get("part", -1)), part, "the same buried part")
	assert_almost_eq((ev2.active["pos"] as Vector3).distance_to(pos), 0.0, 0.01, "the beam stands where it stood")
	# Dug up while the game was closed cannot happen; dug up after the load pays as before.
	w.field.part_found[part] = 1
	ev2._process(0.1)
	assert_true(ev2.active.is_empty(), "digging the part ends the resumed signal")


func test_an_event_that_cannot_come_back_is_dropped_quietly() -> void:
	var w: FakeWorld = _world()
	if w.field.part_pos.is_empty():
		pass_test("no buried parts in the test field")
		return
	var ev: WorldEvents = _events(w)
	ev._process(0.1)
	assert_true(ev.start("rare_part_signal", true))
	var part: int = int(ev.active["part"])
	ev._process(0.1)
	var ev2: WorldEvents = _reload(w, ev)
	w.field.part_found[part] = 1  # e.g. a robot dug it up in the save's last moment
	_toasts = []
	for i: int in 20:
		ev2._process(0.1)
	assert_true(ev2.active.is_empty(), "no event")
	assert_eq(_toasts.size(), 0, "and no message")
	assert_false(WorldEvents.persist_state().has("active"))
	assert_gte(float(WorldEvents.persist_state()["next_in"]), 200.0, "the next event waits the usual gap")


func test_an_old_save_made_during_an_event_waits_the_usual_gap() -> void:
	# A save from before [v15qa]: the countdown had run out, the running event was not written.
	GameState.flags["events"] = {"next_in": -0.02, "recent": ["rain_shower"], "done": {}}
	var w: FakeWorld = _world()
	var ev: WorldEvents = _events(w)
	_toasts = []
	for i: int in 20:
		ev._process(0.1)
	assert_true(ev.active.is_empty(), "no event starts at the load")
	assert_eq(_toasts.size(), 0)
	assert_gte(float(WorldEvents.persist_state()["next_in"]), 200.0)


func test_the_scheduler_still_starts_events_in_play() -> void:
	var w: FakeWorld = _world()
	var ev: WorldEvents = _events(w)
	ev._process(0.1)
	WorldEvents.persist_state()["next_in"] = 0.05
	ev._process(0.1)
	assert_false(ev.active.is_empty(), "a countdown that runs out in play starts an event")
	assert_true(WorldEvents.persist_state().get("active") is Dictionary, "and the save knows it")


func test_part_selection_and_signal_strength_follow_the_curved_surface() -> void:
	var old := JunkCube.planet_radius
	var w := _world()
	var ev := _events(w)
	JunkCube.planet_radius = 1840.0
	var origin := Vector3.RIGHT * JunkCube.planet_radius
	w.patch.global_position = origin
	# On this meridian an x/z-only reading loses nearly the entire first walk.
	w.field.part_pos = PackedVector3Array([
		origin.rotated(Vector3.BACK, 25.0 / JunkCube.planet_radius),
		origin.rotated(Vector3.UP, 34.0 / JunkCube.planet_radius)])
	w.field.part_found = PackedByteArray([0, 0])
	assert_true(ev.start("rare_part_signal", true))
	assert_eq(ev.active.get("part", -1), 0)
	ev._update_signal()
	assert_eq(ev.active.get("progress", ""), tr("Signal %d%%") % 37)
	w.patch.global_position = w.field.part_pos[0]
	ev._update_signal()
	assert_eq(ev.active.get("progress", ""), tr("Signal %d%%") % 100)
	JunkCube.planet_radius = old

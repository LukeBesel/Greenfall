extends GutTest
## O203 (Opus): time accounting across pause, screens, story pauses and the loading screen.
## The full matrix comes from a real headless boot (tools/opus/o203/probe.gd, docs/opus/O203.md).
## These are the minimal, frame-free counterexamples and fences with the game's own code:
##  - WorldEvents (systems/events.gd) is the one progression clock that keeps running behind the
##    loading screen (Loader.active): every other clock (play clock, crew, Bay, Fabricator, depot,
##    stations, research notes) stands still there. A saved event loses its time left during the
##    loader's warm-up and fade, and a new random event can start behind it.
##  - StoryPause (Engine.time_scale 0) hands back the time scale it found (--time-scale runs).
## The two "loader" tests pass on 6762a034 by recording the defect, and assert the fixed behaviour
## once the proposed diff (docs/opus/O203.md) is in.


class FakeWorld extends Node3D:
	var field: HexField
	var patch: Node3D
	var launching: bool = false
	var garden: Garden


var _flags: Dictionary
var _stats: Dictionary
var _loader_was: bool


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_loader_was = Loader.active
	GameState.flags = {"has_baler": true, "has_signal_finder": true}
	GameState.stats = {"hexes_cleaned": 10}


func after_each() -> void:
	Loader.active = _loader_was
	Engine.time_scale = 1.0
	GameState.flags = _flags
	GameState.stats = _stats


func _world() -> FakeWorld:
	var w := FakeWorld.new()
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	w.field = HexField.new(3, 10.0, 5)
	w.field.generate(types, Vector2i(40, 50))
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


static func _body(path: String, head: String) -> String:
	var src: String = FileAccess.get_file_as_string(path)
	var i: int = src.find(head)
	if i < 0:
		return ""
	var j: int = src.find("\nfunc ", i + 10)
	return src.substr(i, (j - i) if j > 0 else -1)


static func _events_gate_loader() -> bool:
	return _body("res://systems/events.gd", "func _paused() -> bool:").contains("Loader.active")


## The reference: the play clock stands still behind the loader (GameState._physics_process).
func test_play_clock_stands_still_behind_the_loader() -> void:
	GameState.stats["time_played"] = 100.0
	Loader.active = true
	for i: int in 60:
		GameState._physics_process(1.0 / 60.0)
	assert_eq(float(GameState.stats["time_played"]), 100.0, "no play time behind the loading screen")
	Loader.active = false
	for i: int in 60:
		GameState._physics_process(1.0 / 60.0)
	assert_almost_eq(float(GameState.stats["time_played"]), 101.0, 0.11, "and it runs again after")


## Minimal counterexample 1: a shower with 90 s left, saved; the next world comes up behind the
## loading screen (warm-up 1.1 s + fade 0.7 s at least on a real display: ui/loading_screen.gd
## MIN_SHOW_S, FADE_OUT_S). Expected: still 90 s when the player sees the world.
func test_a_saved_event_keeps_its_time_behind_the_loader() -> void:
	var w: FakeWorld = _world()
	var ev: WorldEvents = _events(w)
	ev._process(0.1)
	assert_true(ev.start("rain_shower", true), "a shower starts")
	ev.active["left"] = 90.0
	var saved: float = float(ev.active["left"])
	Loader.active = true  # stages 3 (warm-up) and 4 (fade): the new scene already runs
	for i: int in 108:  # 1.8 s at 60 fps
		ev._process(1.0 / 60.0)
	Loader.active = false
	var lost: float = saved - float(ev.active["left"])
	if _events_gate_loader():
		assert_almost_eq(lost, 0.0, 1e-6, "the event's clock stands still behind the loader")
	else:
		gut.p("[O203] 6762a034: the event lost %.3f s behind the loading screen (play clock lost 0)" % lost)
		assert_almost_eq(lost, 1.8, 1e-6, "defect reproduced on base: WorldEvents._paused() does not check Loader.active")


## Minimal counterexample 2: the next random event is due in 0.5 s when a load starts. Expected:
## nothing starts behind the loading screen (tests/test_event_save.gd: "no new event at a load").
func test_no_new_event_starts_behind_the_loader() -> void:
	var w: FakeWorld = _world()
	var ev: WorldEvents = _events(w)
	ev._process(0.1)
	assert_true(ev.active.is_empty())
	WorldEvents.persist_state()["next_in"] = 0.5
	Loader.active = true
	for i: int in 60:
		ev._process(1.0 / 60.0)
	var started_behind: bool = not ev.active.is_empty()
	Loader.active = false
	if _events_gate_loader():
		assert_false(started_behind, "no event starts behind the loading screen")
		assert_almost_eq(float(WorldEvents.persist_state()["next_in"]), 0.5, 1e-6, "its countdown waits")
	else:
		gut.p("[O203] 6762a034: event started behind the loader: %s (%s)" % [started_behind, str(ev.active.get("id", ""))])
		# The fake world has no spot for an event, so start_random() fails and schedules its retry:
		# either way the countdown ran out behind the loader (the real boot starts one: O203.md).
		assert_true(started_behind or float(WorldEvents.persist_state()["next_in"]) > 0.5,
			"defect reproduced on base: the countdown ran out behind the loader (started or retry scheduled)")


## The gate the loader misses is already there for the launch film: the same event holds.
func test_the_launch_flag_already_holds_the_event() -> void:
	var w: FakeWorld = _world()
	var ev: WorldEvents = _events(w)
	ev._process(0.1)
	assert_true(ev.start("rain_shower", true))
	var left: float = float(ev.active["left"])
	w.launching = true
	for i: int in 60:
		ev._process(1.0 / 60.0)
	assert_eq(float(ev.active["left"]), left, "launching holds the event")
	w.launching = false
	ev._process(0.5)
	assert_almost_eq(float(ev.active["left"]), left - 0.5, 1e-6, "and it runs again after")


## A story film's pause sets Engine.time_scale to 0 and must hand back the scale it found: a
## --time-scale=4 run (autoplay, soaks) keeps 4x after the player resumes or skips the film.
func test_story_pause_hands_back_the_time_scale_it_found() -> void:
	var sp := StoryPause.new()
	add_child_autofree(sp)
	Engine.time_scale = 4.0
	sp.set_paused(true)
	assert_eq(Engine.time_scale, 0.0, "the film's clock stops")
	sp.set_paused(true)  # a second press is ignored, not stacked
	sp.set_paused(false)
	assert_eq(Engine.time_scale, 4.0, "4x comes back")
	sp.set_paused(true)
	sp.queue_free()  # skipped / freed while paused: _exit_tree resumes
	await get_tree().process_frame
	assert_eq(Engine.time_scale, 4.0, "freed while paused: 4x comes back")


## Fence over the gates found on 6762a034 (docs/opus/O203.md, "Gate inventory"): the clocks that
## drive progression from a frame delta must stand still behind the loader and during the launch.
func test_gate_inventory() -> void:
	var need := {
		"res://autoload/GameState.gd": ["Loader"],
		"res://robots/sphere/sphere_crew.gd": ["Loader.active or (world and world.get(\"launching\") == true)"],
		"res://robots/sphere/sphere_fleet.gd": ["not Loader.active and not (world and world.get(\"launching\") == true)"],
		"res://robots/fabricator/bot_fabricator.gd": ["Loader.active or (world and world.get(\"launching\") == true)"],
		"res://automation/depot.gd": ["if Loader.active or (world and world.get(\"launching\") == true):"],
		"res://automation/stations.gd": ["return Loader.active or (world != null and world.get(\"launching\") == true)"],
		"res://systems/research.gd": ["if not get_tree().paused and not Loader.active:"],
		"res://autoload/SaveManager.gd": ["if loading():"],
	}
	for path: String in need:
		var src: String = FileAccess.get_file_as_string(path)
		for s: String in need[path]:
			assert_true(src.contains(s), "%s keeps its gate: %s" % [path, s])
	# Known gaps on 6762a034 (ok to close; a new one is not): events and contracts read neither
	# Loader.active (both) nor launching (contracts). Contracts' auto-accepted requests have no
	# deadline (Contracts.auto_accept), so only their offer rotation moves.
	var c: String = _body("res://systems/contracts.gd", "func _process(delta: float) -> void:")
	gut.p("[O203] contracts gate loader=%s launching=%s; events gate loader=%s" % [c.contains("Loader.active"), c.contains("launching"), _events_gate_loader()])
	assert_true(Contracts.auto_accept, "contracts carry no deadline that a loader could eat")


## Story beats timed with get_tree().create_timer(t) use Godot's default process_always = true:
## they count on behind the pause menu (and the loader). On 6762a034 this times the first seed
## film's grant (story/first_seed.gd take_tin: seeds + tool after _total_time() + 1 s), WREN's
## brief fallback (objectives.gd 30 s), the next-step card (NEXT_DELAY_S) and the telescope view.
## The game's own pausable form is create_timer(t, false) (bloom, late_director, eggs, robots).
func test_a_default_scene_tree_timer_runs_behind_the_pause_menu() -> void:
	var was: bool = get_tree().paused
	get_tree().paused = true
	var always := get_tree().create_timer(0.05)
	var held := get_tree().create_timer(0.05, false)
	for i: int in 120:
		if always.time_left <= 0.0:
			break
		await get_tree().process_frame
	var always_left: float = always.time_left
	var held_left: float = held.time_left
	get_tree().paused = was
	assert_eq(always_left, 0.0, "create_timer(t) ran out while the tree was paused")
	assert_almost_eq(held_left, 0.05, 1e-6, "create_timer(t, false) waited")

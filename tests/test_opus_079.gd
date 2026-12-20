extends GutTest
## O079: six milestone events in one frame, and across travel (Loader / film / scene change).
## Every check runs the production message line (ui/subtitles.gd Subtitles) fed through the
## production HUD.show_toast (connected to EventBus.toast exactly as HUD._ready does), and where a
## source is named, the production emitter itself (systems/thermal_control.gd tick).
## A "critical instruction" here = a one-shot line whose gate (Once / flag) is consumed when it is
## emitted: if the bar drops it, nothing ever says it again.
## Assertions marked FINDING lock the base behaviour that O079 reports as a defect; flip them when
## the proposed patch in docs/opus/O079.md lands (set O079_PATCHED=1 to run the patched expectations).

const ControlUnit = preload("res://systems/thermal_control.gd")

class Ground extends Node:
	var sky_director: SkyDirector
	var field: HexField

var _old_flags: Dictionary
var _old_stats: Dictionary
var _old_pid: String
var _old_upgrades: Dictionary
var _old_profile: Dictionary
var _hud: HUD
var _patched := OS.get_environment("O079_PATCHED") == "1"


func before_each() -> void:
	_old_flags = GameState.flags
	_old_stats = GameState.stats
	_old_upgrades = GameState.upgrades
	_old_pid = PlanetCfg.current
	_old_profile = CradleMode.profile
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	Subtitles.film_holds_toasts = false
	Loader.active = false
	_hud = HUD.new()  # not in the tree: only its show_toast routing is used (no node access)
	EventBus.toast.connect(_hud.show_toast)


func after_each() -> void:
	if EventBus.toast.is_connected(_hud.show_toast):
		EventBus.toast.disconnect(_hud.show_toast)
	_hud.free()
	GameState.flags = _old_flags
	GameState.stats = _old_stats
	GameState.upgrades = _old_upgrades
	PlanetCfg.current = _old_pid
	CradleMode.profile = _old_profile
	Subtitles.film_holds_toasts = false
	Loader.active = false


func _bar() -> Subtitles:
	var s := Subtitles.new()
	add_child_autofree(s)
	return s


## Steps the bar; returns [[page text, bar clock], ...] for every new page that came up.
func _run(s: Subtitles, seconds: float, dt: float = 0.05) -> Array:
	var seen: Array = []
	var t := 0.0
	var last := ""
	while t < seconds:
		s._process(dt)
		t += dt
		var cur := s.current_text()
		if cur != "" and cur != last:
			seen.append([cur, s._clock])
		last = cur
	return seen


## Times `text` came up (a long line is paged: its first page counts once).
func _count(seen: Array, text: String) -> int:
	var n := 0
	for e: Array in seen:
		var page := str(e[0]).strip_edges()
		if page == text or (page.length() >= 12 and text.begins_with(page)):
			n += 1
	return n


## Six production milestone lines (real strings from their emitters), emitted in one frame.
func _six_story() -> Array[String]:
	return [
		"Rocket upgraded: Mk II.",                                  # automation/rocket_tiers.gd
		"Garden Row is awake. Old Town keeps cleaning when you fly on.",  # hub_purpose.gd wake
		"Intercepted: Harbour log.",                               # homeward_director.gd
		"The last seed is in the ground. Everything is ready.",     # homeward_director.gd
		"Verdance Bloom: First Meadow.",                           # bloom.gd label
		"Meet Widget-65!",                                         # first robot
	]


func test_six_story_milestones_in_one_frame_each_show_once() -> void:
	GameState.stats["robots_built"] = 1
	var s := _bar()
	for t: String in _six_story():
		EventBus.toast.emit(t, "story")
	var seen := _run(s, 120.0)
	for t: String in _six_story():
		assert_eq(_count(seen, t), 1, "shown exactly once: " + t)
	assert_eq(seen.size(), 6)


func test_six_story_milestones_during_landing_wait_and_show_once() -> void:
	GameState.stats["robots_built"] = 1
	var s := _bar()
	Loader.active = true  # the loading screen is up (launch / landing / Continue)
	for t: String in _six_story():
		EventBus.toast.emit(t, "story")
	var during := _run(s, 90.0)
	assert_eq(during.size(), 0, "nothing shows under the loader")
	assert_eq(s._clock, 0.0, "the bar's clock rests under the loader: nothing ages")
	Loader.active = false
	s._next()  # what the first post-loader queue_* call or phase-5 tick does
	var seen := _run(s, 120.0)
	for t: String in _six_story():
		assert_eq(_count(seen, t), 1, "after landing, shown once: " + t)


func test_six_milestones_under_a_launch_film_are_held_then_shown_once() -> void:
	GameState.stats["robots_built"] = 1
	var s := _bar()
	EventBus.toast.emit("Rocket upgraded: Mk II.", "story")
	_run(s, 1.0)  # first one is on screen when the film takes the bar
	Subtitles.film_hold(true)
	for t: String in _six_story().slice(1):
		EventBus.toast.emit(t, "story")
	assert_eq(_run(s, 60.0).size(), 0, "the film owns the bar")
	Subtitles.film_hold(false)
	var seen := _run(s, 160.0)
	for t: String in _six_story():
		assert_eq(_count(seen, t), 1, "after the film, shown once: " + t)


## FINDING C (bar): six story milestones in one frame plus the first research receipt, whose
## "goal" kind is chosen by Once.take("toast_first_research") (systems/research.gd _on_completed).
## Story (prio 2) is queued ahead of it and the pace lets 3 starts per 32 s, so the goal line
## reaches the head after ~64 s and is dropped as stale (STALE_S[1] = 45 s). Once is spent.
func test_goal_receipt_behind_six_story_milestones_is_dropped() -> void:
	GameState.stats["robots_built"] = 1
	var s := _bar()
	for t: String in _six_story():
		EventBus.toast.emit(t, "story")
	var kind := "goal" if Once.take("toast_first_research") else "reward"  # research.gd:779
	EventBus.toast.emit("Research complete: Magnetizer.", kind)
	var seen := _run(s, 160.0)
	for t: String in _six_story():
		assert_eq(_count(seen, t), 1, "story shown once: " + t)
	var n := _count(seen, "Research complete: Magnetizer.")
	print("O079 six story + first research goal: goal shown %d; starts at %s" % [n, str(seen.map(func(e: Array) -> float: return snappedf(float(e[1]), 0.1)))])
	assert_true(Once.done("toast_first_research"))
	if _patched:
		assert_eq(n, 1, "patched: the one-shot receipt waits its turn")
	else:
		assert_eq(n, 0, "FINDING C: dropped as stale behind the story burst")


## FINDING A (bar): a burst of one-shot how-to hints. HINT_GAP_S (20 s) x the hint index passes
## STALE_S[1] (45 s) at the 4th hint, so hints 4..6 are silently dropped by _next().
func test_burst_of_six_hints_drops_the_later_ones() -> void:
	GameState.stats["robots_built"] = 1
	var s := _bar()
	var hints: Array[String] = [
		"Baler fitted. Fill your chest, then press [B] to make a bale.",
		"Frost building. Boost to warm up or cross clean ground. Fit a Heater at the workbench.",
		"A dry old seed, still sealed in its husk. Junk hides a few of these.",
		"The press is cold. Grow something first: it runs on what plants leave behind.",
		"Picked up: Bench. Put it down somewhere else, or leave it in storage.",
		"Saved Widget's build as the Scoop crew preset.",
	]
	for h: String in hints:
		EventBus.toast.emit(h, "hint")
	var seen := _run(s, 200.0)
	var shown := 0
	for h: String in hints:
		var n := _count(seen, h)
		assert_lte(n, 1, "never repeated: " + h)
		shown += n
	print("O079 burst of 6 hints: %d shown, %d dropped; starts at %s" % [shown, 6 - shown, str(seen.map(func(e: Array) -> float: return snappedf(float(e[1]), 0.1)))])
	if _patched:
		assert_eq(shown, 6, "patched: every one-shot hint is shown")
	else:
		assert_eq(shown, 3, "FINDING A: hints 4-6 go stale (45 s) behind the 20 s hint gap")


## FINDING B (production emitter): Rime arrival. A new planet starts with GameState.new_game() stats
## (robots_built 0; kit robots do not count), so Subtitles.hints_wait() is true and HUD.show_toast
## cuts every "hint". ThermalControl consumes Once("climate_rime") in the same call: the only
## "Fit a Heater" instruction in play is lost for this save.
func test_rime_climate_instruction_is_lost_on_arrival() -> void:
	CradleMode.profile = {"current": 2, "worlds": [{}, {}, {"planet": "rime"}]}  # a later world, as travel_to_planet leaves it
	PlanetCfg.current = "rime"
	var world := Ground.new()
	autofree(world)
	world.sky_director = SkyDirector.new()
	autofree(world.sky_director)
	world.sky_director.snow = 1.0
	world.sky_director.daylight = 0.0
	var s := _bar()
	var unit := ControlUnit.new()
	var t := 0.0
	while t < 60.0 and not Once.done("climate_rime"):
		unit.tick(1.0, world, Vector3.ZERO, -1, false, false)
		t += 1.0
	assert_true(Once.done("climate_rime"), "the warning threshold was crossed at %.0f s" % t)
	var seen := _run(s, 30.0)
	var said := seen.any(func(e: Array) -> bool: return str(e[0]).contains("Heater"))
	print("O079 Rime climate tip: once consumed=%s shown=%s robots_built=%s" % [Once.done("climate_rime"), said, GameState.stats.get("robots_built", 0)])
	if _patched:
		assert_true(said, "patched: the one-shot climate instruction reaches the bar")
	else:
		assert_false(said, "FINDING B: cut by hints_wait() after Once was consumed")
	# Later the player builds a robot and frosts over again: Once is spent, nothing is said.
	GameState.stats["robots_built"] = 1
	unit.load_fraction = 0.0
	t = 0.0
	while t < 60.0 and unit.load_fraction < ControlUnit.WARN:
		unit.tick(1.0, world, Vector3.ZERO, -1, false, false)
		t += 1.0
	var again := _run(s, 30.0).any(func(e: Array) -> bool: return str(e[0]).contains("Heater"))
	assert_false(again, "a one-shot line is never repeated (by design)")


## Low-priority repetition: a merged "info" line re-emitted every frame shows at most once per
## page cycle and never more than PACE_MAX starts per window, and never delays a story line.
func test_repeated_low_priority_line_does_not_starve_story() -> void:
	GameState.stats["robots_built"] = 1
	var s := _bar()
	var seen: Array = []
	var t := 0.0
	var last := ""
	var story_at := -1.0
	while t < 64.0:
		EventBus.toast.emit("Old Town grows: level %d." % (2 + int(t) % 4), "info")
		if is_equal_approx(t, 10.0):
			EventBus.toast.emit("Rocket upgraded: Mk II.", "story")
		s._process(0.05)
		t = snappedf(t + 0.05, 0.05)
		var cur := s.current_text()
		if cur != "" and cur != last:
			seen.append([cur, s._clock])
			if cur == "Rocket upgraded: Mk II." and story_at < 0.0:
				story_at = s._clock
		last = cur
	var info_pages := seen.filter(func(e: Array) -> bool: return str(e[0]).contains("grows")).size()
	print("O079 info spam 64 s: %d info pages, story at %.1f s, starts_total=%d" % [info_pages, story_at, s.starts_total])
	assert_eq(_count(seen, "Rocket upgraded: Mk II."), 1)
	assert_lte(info_pages, 6, "at most PACE_MAX starts per 32 s window")
	assert_true(story_at >= 0.0 and story_at < 32.0 + 10.0, "the story line takes the next free slot")


## Scene change (planet travel / Continue): the bar's queue lives on the Subtitles node of the old
## scene. A one-shot line queued but not yet shown when the scene goes is gone; its Once stays spent.
func test_queued_one_shot_line_is_lost_when_the_scene_changes() -> void:
	GameState.stats["robots_built"] = 1
	var s := Subtitles.new()
	add_child(s)
	for t: String in _six_story():
		EventBus.toast.emit(t, "story")
	if Once.take("toast_first_research"):
		EventBus.toast.emit("Research complete: Magnetizer.", "goal")  # systems/research.gd _on_completed
	_run(s, 3.0)
	var pending := s._queue.size()
	s.free()  # the old scene leaves the tree (CradleMode._change_scene -> Loader.goto)
	var s2 := _bar()
	var seen := _run(s2, 120.0)
	print("O079 travel with %d lines queued: %d shown on the new scene" % [pending, seen.size()])
	assert_gt(pending, 0)
	assert_eq(seen.size(), 0, "documented: queued toasts do not survive a scene change")
	assert_true(Once.done("toast_first_research"), "and the one-shot gate is already spent")

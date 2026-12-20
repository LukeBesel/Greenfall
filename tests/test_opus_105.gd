extends GutTest
## O105 · Bot Bay build duration on the real production clock (SphereFleet._process ->
## advance_orders), with Lumi at the Bay, Lumi at another yard, the tree paused (pause menu /
## system map), a launch or loading screen in progress, Lumi on another planet, and a save /
## Continue at fractional progress through the real save format (GameState.to_dict ->
## SaveManager.write_dict -> read_dict -> migrate -> GameState.from_dict). A finished order must
## wait for the player's manual release: never auto-released, refunded or dropped.
##
## Real production objects: SphereGrid/SphereCrew (three hubs on a level-5 globe), SphereFleet in
## the SceneTree (its own _process runs on real frames), BotBay nodes, the Bay screen row
## (BenchBots._assembly_row), GameState/SaveManager serialization. Fixture parts (as
## tests/test_crew_v6.gd and opus/O104): the slice world is a bare Node3D with `launching`, Lumi is
## a teleported Node3D, Engine.time_scale is raised so a 60 s build takes ~3 real seconds.

const TYPES: Array[String] = ["scoopie", "haulbug", "multibot", "finder"]
const SCALE := 20.0
const SAVE_PATH := "user://o105_probe.save"

var _g: SphereGrid
var _t: SphereTerrain


class RolloutYard extends Node3D:
	var launching := false
	var fleet: SphereFleet
	var _ruin_bits := {}


## Sums _process delta like any gameplay node under the yard (same pause rules as the fleet).
class Clock extends Node:
	var game_s := 0.0
	var frames := 0
	var max_dt := 0.0
	func _process(delta: float) -> void:
		game_s += delta
		frames += 1
		max_dt = maxf(max_dt, delta)


class Rig:
	var crew: SphereCrew
	var fleet: SphereFleet
	var yard: RolloutYard
	var lumi: Node3D
	var clock: Clock
	var always: Clock
	var bays: Array[BotBay] = []
	var hubs: Array[int] = []


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


var _old: Dictionary = {}
var _old_planet: Variant
var _old_scale := 1.0
var _toasts: Array[String] = []


func _on_toast(text: String, _kind: String = "") -> void:
	_toasts.append(text)


func before_each() -> void:
	_old = GameState.to_dict()
	_old_planet = PlanetCfg.current
	_old_scale = Engine.time_scale
	PlanetCfg.current = "verdance"
	var done: Array = []
	for rid: String in TYPES:
		done.append(Research.robot_requirement(rid))
	GameState.flags = {"bench_tier": 2, "research": {"done": done}}
	GameState.stats = {}
	GameState.orbit = {"bot_bays": {"1": true, "2": true}}
	GameState.world = {"hub_level": 1}
	GameState.currencies = {"cubes": BigNum.from_float(1.0e9), "parts": BigNum.from_float(1.0e7)}
	_toasts = []
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	get_tree().paused = false
	Loader.active = false
	Engine.time_scale = _old_scale
	if EventBus.toast.is_connected(_on_toast):
		EventBus.toast.disconnect(_on_toast)
	GameState.from_dict(_old)
	PlanetCfg.current = _old_planet
	for ext: String in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(SAVE_PATH + ext):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH + ext))


func _pick_hubs() -> Array[int]:
	var out: Array[int] = [100]
	while out.size() < 3:
		var best := -1
		var bd := -1.0
		for c: int in range(0, _g.cell_count(), 7):
			var d := INF
			for h: int in out:
				d = minf(d, _g.distance_m(h, c))
			if d > bd:
				bd = d
				best = c
		out.append(best)
	return out


func _rig() -> Rig:
	var r := Rig.new()
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	r.crew = SphereCrew.new()
	r.crew.visuals = false
	add_child_autofree(r.crew)
	r.crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	r.hubs = _pick_hubs()
	r.crew.hub_cell = r.hubs[0]
	r.crew.depot_cell = r.hubs[0]
	r.crew.hubs = PackedInt32Array(r.hubs)
	r.lumi = Node3D.new()
	add_child_autofree(r.lumi)
	r.crew.focus = r.lumi
	r.yard = RolloutYard.new()
	add_child_autofree(r.yard)
	r.fleet = SphereFleet.new()
	r.yard.fleet = r.fleet
	r.fleet.world = r.yard
	r.fleet.crew = r.crew
	r.yard.add_child(r.fleet)
	r.clock = Clock.new()
	r.yard.add_child(r.clock)
	r.always = Clock.new()
	r.always.process_mode = Node.PROCESS_MODE_ALWAYS
	r.yard.add_child(r.always)
	for i: int in r.hubs.size():
		var bay := BotBay.new()
		r.yard.add_child(bay)
		bay.setup(r.yard, BotBay.HOME if i == 0 else str(i))
		var frame := SphereGrid.frame(_g.centers[r.hubs[i]])
		bay.global_transform = Transform3D(frame, surface.ground(_g.centers[r.hubs[i]]) + frame * Vector3(8.0, 0.0, 7.6))
		r.bays.append(bay)
	_go(r, 0)
	return r


func _go(r: Rig, i: int) -> void:
	r.lumi.global_position = r.crew.surface.ground(_g.centers[r.hubs[i]])


func _left(r: Rig, i: int = 0) -> float:
	return float(r.fleet.bay_orders().get(r.bays[i].key, {}).get("left", -1.0))


func _ready_toasts() -> int:
	var n := 0
	for t: String in _toasts:
		if t.contains("ready!"):
			n += 1
	return n


## Waits real frames until `cond` is true (or max_real_s passes). Returns the yard clock's game time spent.
func _run_until(r: Rig, cond: Callable, max_real_s: float = 8.0) -> float:
	var t0 := r.clock.game_s
	var until := Time.get_ticks_msec() + int(max_real_s * 1000.0)
	while not cond.call() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	return r.clock.game_s - t0


func _run_game_s(r: Rig, game_s: float, max_real_s: float = 8.0) -> void:
	var a := r.always.game_s
	var until := Time.get_ticks_msec() + int(max_real_s * 1000.0)
	while r.always.game_s - a < game_s and Time.get_ticks_msec() < until:
		await get_tree().process_frame


func _row(r: Rig, i: int, rid: String) -> Dictionary:
	var item := {"table": [], "price": {}, "reason": "", "requires": "", "desc": "", "state": "", "tag": "", "action": ""}
	BenchBots._assembly_row(item, r.fleet, r.bays[i], rid)
	return item


## Measures one full build on real frames. Returns game seconds from payment to ready.
func _timed_build(r: Rig, bay_i: int, rid: String) -> float:
	assert_true(r.fleet.start_order(r.bays[bay_i], rid), "order paid at bay %d" % bay_i)
	return await _run_until(r, func() -> bool: return _left(r, bay_i) == 0.0)


func _assert_one_frame_of(measured: float, expect: float, r: Rig, what: String) -> void:
	# The order is paid between frames; the clock and the fleet see the same deltas. Allow one frame.
	var slack := r.clock.max_dt + 1.0e-6
	assert_almost_eq(measured, expect, slack, "%s: %.3f game s (expected %.1f, one frame = %.3f s)" % [what, measured, expect, r.clock.max_dt])
	gut.p("[O105] %s: %.3f game s, frames=%d, max frame %.4f s" % [what, measured, r.clock.frames, r.clock.max_dt])


# --- 1, 2 · Lumi at the Bay and Lumi at another yard -------------------------------------------

func test_build_takes_sixty_game_seconds_with_lumi_at_the_bay() -> void:
	Engine.time_scale = SCALE
	var r := _rig()
	var real0 := Time.get_ticks_usec()
	var dur := await _timed_build(r, 0, "scoopie")
	var real := (Time.get_ticks_usec() - real0) * 1.0e-6
	_assert_one_frame_of(dur, SphereFleet.ASSEMBLY_SECONDS, r, "at Bay")
	gut.p("[O105] at Bay real %.3f s x time_scale %.0f = %.2f" % [real, SCALE, real * SCALE])
	assert_eq(_ready_toasts(), 1, "one ready toast")


func test_build_takes_sixty_game_seconds_with_lumi_at_another_yard() -> void:
	Engine.time_scale = SCALE
	var r := _rig()
	assert_true(r.fleet.start_order(r.bays[0], "haulbug"))
	_go(r, 2)  # walk away to the far yard right after paying
	var dur := await _run_until(r, func() -> bool: return _left(r, 0) == 0.0)
	_assert_one_frame_of(dur, SphereFleet.ASSEMBLY_SECONDS, r, "home Bay with Lumi at yard 2")
	# The far yard's own Bay builds in parallel at the same rate.
	_go(r, 1)
	var d2 := await _timed_build(r, 1, "scoopie")
	_assert_one_frame_of(d2, SphereFleet.ASSEMBLY_SECONDS, r, "yard 1 Bay with Lumi there")


# --- 3 · Paused tree (pause menu, system map, locker...) ---------------------------------------

func test_paused_tree_freezes_the_build_and_resumes_exactly() -> void:
	Engine.time_scale = SCALE
	var r := _rig()
	assert_true(r.fleet.start_order(r.bays[0], "scoopie"))
	await _run_game_s(r, 20.0)
	var before := _left(r)
	var game_before := r.clock.game_s
	get_tree().paused = true  # what ui/pause_menu.gd open_menu() and ui/system_map.gd do
	assert_false(r.fleet.can_process(), "fleet stops with the tree")
	var a0 := r.always.game_s
	await _run_game_s(r, 30.0)
	var paused_for := r.always.game_s - a0
	assert_eq(_left(r), before, "no build progress while paused (%.1f game s paused)" % paused_for)
	assert_eq(r.clock.game_s, game_before, "gameplay clock frozen too")
	get_tree().paused = false
	var rest := await _run_until(r, func() -> bool: return _left(r) == 0.0)
	_assert_one_frame_of(rest, before, r, "remaining after unpause")
	gut.p("[O105] paused %.2f game s; wall-clock build = 60 + paused" % paused_for)


# --- 4 · Travel: launch, loading screen, another planet ----------------------------------------

func test_launch_and_loading_screen_freeze_the_build() -> void:
	Engine.time_scale = SCALE
	var r := _rig()
	assert_true(r.fleet.start_order(r.bays[0], "multibot"))
	await _run_game_s(r, 10.0)
	var before := _left(r)
	r.yard.launching = true
	await _run_game_s(r, 15.0)
	assert_eq(_left(r), before, "launching: frozen")
	r.yard.launching = false
	Loader.active = true
	await _run_game_s(r, 15.0)
	assert_eq(_left(r), before, "loading screen: frozen")
	Loader.active = false
	var rest := await _run_until(r, func() -> bool: return _left(r) == 0.0)
	_assert_one_frame_of(rest, before, r, "remaining after launch/loading")


func test_order_on_another_planet_neither_advances_nor_is_lost() -> void:
	Engine.time_scale = SCALE
	var r := _rig()
	assert_true(r.fleet.start_order(r.bays[0], "scoopie"))
	await _run_game_s(r, 25.0)
	var before := _left(r)
	var saved: Dictionary = r.fleet.bay_orders().duplicate(true)
	PlanetCfg.current = "ochre"  # Lumi is on another world; its fleet reads that world's orders
	assert_true(r.fleet.bay_orders().is_empty(), "ochre has its own order book")
	await _run_game_s(r, 120.0, 12.0)
	PlanetCfg.current = "verdance"
	assert_eq(_left(r), before, "a trip neither advances nor drops the Verdance order")
	assert_eq(r.fleet.bay_orders(), saved, "order intact (type, receipt)")
	var rest := await _run_until(r, func() -> bool: return _left(r) == 0.0)
	_assert_one_frame_of(rest, before, r, "remaining after the trip")


# --- 5 · Save and Continue at fractional progress ----------------------------------------------

func _continue_through_save() -> void:
	var d := GameState.to_dict()
	assert_true(SaveManager.write_dict(SAVE_PATH, d), "real save writer")
	var back := SaveManager.read_dict(SAVE_PATH)
	assert_true(SaveManager.well_formed(back), "well formed")
	GameState.from_dict(SaveManager.migrate(back))


func test_reload_at_fractional_progress_keeps_the_exact_remaining_time() -> void:
	Engine.time_scale = SCALE
	var r := _rig()
	assert_true(r.fleet.start_order(r.bays[0], "scoopie"))
	await _run_game_s(r, 23.37)
	var before := _left(r)
	assert_true(before > 0.0 and before < 60.0 and before != floorf(before), "fractional: %.6f" % before)
	var cubes := GameState.get_currency("cubes").to_float()
	r.fleet.set_process(false)
	_continue_through_save()
	var after := _left(r)
	assert_almost_eq(after, before, 1.0e-9, "remaining survives the save (%.9f -> %.9f)" % [before, after])
	assert_eq(GameState.get_currency("cubes").to_float(), cubes, "no refund or second charge")
	# A fresh slice (as Continue builds) picks the order up.
	var r2 := _rig()
	var rest := await _run_until(r2, func() -> bool: return _left(r2) == 0.0)
	_assert_one_frame_of(rest, before, r2, "remaining after Continue")


## Edge values the JSON writer could round across the 1e-8 snap or the ready test.
func test_tiny_and_whole_remainders_survive_the_save_format() -> void:
	var r := _rig()
	r.fleet.set_process(false)
	for left: float in [1.0e-7, 5.0e-9, 0.999999999, 59.99999999, 1.0 / 3.0, 0.1 + 0.2]:
		GameState.flags["bay_orders_verdance"] = {BotBay.HOME: {"type": "scoopie", "paid": {"parts": 1.0, "cubes": 2.0}, "left": left}}
		_continue_through_save()
		var got := _left(r)
		assert_almost_eq(got, left, 1.0e-12, "left %s -> %s" % [str(left), str(got)])
		assert_true(got > 0.0, "an unfinished order stays unfinished after the save (%s)" % str(left))


# --- 6 · Manual release is respected -----------------------------------------------------------

func test_ready_order_waits_for_manual_release_through_time_trips_and_reload() -> void:
	Engine.time_scale = SCALE
	var r := _rig()
	var robots0 := r.crew.robots().size()
	assert_false(r.fleet.release_order(r.bays[0], "scoopie"), "nothing to release yet")
	assert_true(r.fleet.start_order(r.bays[0], "scoopie"))
	var cubes := GameState.get_currency("cubes").to_float()
	var parts := GameState.get_currency("parts").to_float()
	await _run_game_s(r, 30.0)
	assert_false(r.fleet.release_order(r.bays[0], "scoopie"), "cannot release mid-build")
	assert_false(_row(r, 0, "scoopie").has("act"), "Bay row offers no action mid-build")
	await _run_until(r, func() -> bool: return _left(r) == 0.0)
	# Ten more minutes on real frames, Lumi away, then direct big steps, a trip and a Continue.
	_go(r, 2)
	await _run_game_s(r, 120.0, 12.0)
	r.fleet.advance_orders(3600.0)
	PlanetCfg.current = "ochre"
	r.fleet.advance_orders(3600.0)
	PlanetCfg.current = "verdance"
	r.fleet.set_process(false)
	_continue_through_save()
	var r2 := _rig()
	_go(r2, 2)
	await _run_game_s(r2, 30.0)
	assert_eq(r2.fleet.bay_orders().size(), 1, "the finished order is still waiting")
	assert_eq(_left(r2), 0.0, "still ready")
	assert_eq(r2.crew.robots().size(), robots0, "never auto-released")
	assert_eq(GameState.get_currency("cubes").to_float(), cubes, "never auto-refunded (cubes)")
	assert_eq(GameState.get_currency("parts").to_float(), parts, "never auto-refunded (parts)")
	assert_eq(_ready_toasts(), 1, "one ready toast, not repeated after Continue or big steps")
	var row := _row(r2, 0, "scoopie")
	assert_eq(row.get("state"), "ready")
	assert_true(str(row.get("action")).begins_with("Release"), "row offers Release: %s" % row.get("action"))
	# The player releases it at the Bay.
	_go(r2, 0)
	assert_true(r2.fleet.release_order(r2.bays[0], "scoopie"), "manual release")
	assert_eq(r2.crew.robots().size(), robots0 + 1, "exactly one robot")
	assert_true(r2.fleet.bay_orders().is_empty(), "order consumed")
	assert_false(r2.fleet.release_order(r2.bays[0], "scoopie"), "second press does nothing")
	assert_eq(r2.crew.robots().size(), robots0 + 1)
	assert_eq(GameState.get_currency("cubes").to_float(), cubes, "no money back after release")


## Nothing in production other than the Bay screen row calls release_order.
func test_only_the_bay_row_releases() -> void:
	var hits: Array[String] = []
	for dir: String in ["res://robots", "res://systems", "res://automation", "res://planet", "res://ui", "res://story", "res://autoload"]:
		_scan(dir, hits)
	assert_eq(hits, ["res://ui/bench_bots.gd"] as Array[String], "release_order callers: %s" % [hits])


func _scan(dir: String, hits: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f: String in d.get_files():
		if f.ends_with(".gd") and not (dir + "/" + f).ends_with("sphere_fleet.gd"):
			if FileAccess.get_file_as_string(dir + "/" + f).contains("release_order("):
				hits.append(dir + "/" + f)
	for sub: String in d.get_directories():
		_scan(dir + "/" + sub, hits)

extends GutTest
## O228 · Anvil's heat cooldown (the thermostat reset, systems/thermal_control.gd) across pause,
## save + reload and leaving / returning, with no Air Conditioner or only the cheap first level.
## Production ThermalControl configured from data/planets.json "anvil" (air_conditioner, 34 s,
## night_heat 0.68). The reset is a 7 s refusal of the boost (player/patch.gd) and nothing else.
## Reload goes through the real GameState.to_dict -> SaveManager.write_dict / read_dict ->
## GameState.from_dict, into a fresh unit configured exactly as ThermalControl.tick does
## (configure(pid, flags[FLAG]) then erase(FLAG)).

const ControlUnit = preload("res://systems/thermal_control.gd")
const DT := 1.0 / 60.0
var _flags_before: Dictionary
var _dir: String


func before_all() -> void:
	_flags_before = GameState.flags.duplicate(true)
	_dir = OS.get_user_data_dir().path_join("o228")
	DirAccess.make_dir_recursive_absolute(_dir)


func after_all() -> void:
	GameState.flags = _flags_before


func _anvil(saved: Dictionary = {}) -> RefCounted:
	var t: RefCounted = ControlUnit.new()
	t.configure("anvil", saved)
	return t


## One active tick as Patch takes it: advance, then keep the snapshot in GameState.flags as tick() does.
func _tick(t: RefCounted, boosting: bool, day: float, rain: float, shelter: bool, resistance: float) -> void:
	var prev: float = t.load_fraction
	t.advance(DT, boosting, false, day, rain, 0.0, shelter, false, resistance)
	if not is_equal_approx(prev, t.load_fraction):
		if t.load_fraction <= 0.0:
			GameState.flags.erase(ControlUnit.FLAG)
		else:
			GameState.flags[ControlUnit.FLAG] = t.snapshot()


## Save to disk and Continue into a fresh unit, as a new Patch's first tick would.
func _reload(i: int) -> RefCounted:
	var path := _dir.path_join("slot_%d.save" % i)
	assert_true(SaveManager.write_dict(path, GameState.to_dict()), "wrote " + path)
	var d: Dictionary = SaveManager.read_dict(path)
	assert_false(d.is_empty(), "read back")
	GameState.flags = (d.get("flags", {}) as Dictionary).duplicate(true)
	var stored: Variant = GameState.flags.get(ControlUnit.FLAG)
	var t := _anvil(stored if stored is Dictionary else {})
	GameState.flags.erase(ControlUnit.FLAG)
	return t


func test_anvil_is_the_heat_case_and_low_resources_mean_no_resistance() -> void:
	var t := _anvil()
	assert_eq(t.module, "air_conditioner")
	assert_false(t.cold)
	assert_almost_eq(t._seconds, 34.0, 1e-6)
	assert_almost_eq(t._floor, 0.68, 1e-6)
	assert_eq(Economy.resistance("air_conditioner", 0), 0.0, "nothing bought: no resistance")
	assert_almost_eq(Economy.resistance("air_conditioner", 1), 0.65, 1e-6)
	assert_eq(Economy.resistance("air_conditioner", 2), 1.0)


## A held boost at noon, no Air Conditioner: the boost is refused for exactly RESET_S active
## seconds per reset however the reset is cut up by pauses and reloads. Each split point between
## 0 and 7 s (0.25 s steps), one pause (no ticks: a paused tree runs no _physics_process) and one
## save + Continue at that point.
func test_cooldown_is_neither_lost_nor_extended_by_pause_or_reload() -> void:
	var splits := 0
	for k: int in 29:
		GameState.flags.erase(ControlUnit.FLAG)
		var t := _anvil()
		var guard := 0
		while t.reset_left <= 0.0 and guard < 60 * 300:
			_tick(t, true, 1.0, 0.0, false, 0.0)
			guard += 1
		assert_gt(t.reset_left, 0.0, "held boost at noon overheats")
		var refused := 0.0
		var split_at: float = 0.25 * k
		var paused := false
		var reloaded := false
		while t.reset_left > 0.0:
			if not paused and refused >= split_at:
				paused = true  # 30 paused seconds: no ticks at all
			if not reloaded and refused >= split_at:
				var before: Dictionary = t.snapshot()
				t = _reload(k)
				reloaded = true
				assert_almost_eq(t.reset_left, float(before["reset"]), 1e-6, "split %.2f: reset survives the reload" % split_at)
				assert_almost_eq(t.load_fraction, float(before["load"]), 1e-6, "split %.2f: load survives the reload" % split_at)
			_tick(t, true, 1.0, 0.0, false, 0.0)
			refused += DT
		assert_almost_eq(refused, ControlUnit.RESET_S, DT * 1.5, "split %.2f: one reset refuses %.3f s" % [split_at, refused])
		assert_almost_eq(t.load_fraction, ControlUnit.SAFE, 0.01, "ends at the safe load")
		splits += 1
	assert_eq(splits, 29)


## Continue in shelter (the start site, any built base within SHELTER_M) finishes the reset three
## times faster; Continue in the open runs it at the normal rate. Neither adds a second reset.
func test_continue_mid_reset_in_shelter_or_open() -> void:
	for shelter: bool in [false, true]:
		GameState.flags = {ControlUnit.FLAG: {"planet": "anvil", "load": 0.9, "reset": 6.0}}
		var t := _reload(100 + int(shelter))
		assert_almost_eq(t.reset_left, 6.0, 1e-6)
		var refused := 0.0
		while t.reset_left > 0.0:
			_tick(t, false, 1.0, 0.0, shelter, 0.0)
			refused += DT
		assert_almost_eq(refused, 6.0 / (3.0 if shelter else 1.0), DT * 1.5, "shelter %s" % shelter)
		for i: int in 60 * 60:
			_tick(t, false, 1.0, 0.0, shelter, 0.0)
			assert_eq(t.reset_left, 0.0, "idle afterwards never overheats (shelter %s)" % shelter)
			if t.reset_left > 0.0:
				break


## Leaving Anvil (any other planet's first tick) drops Anvil's stored heat. Coming back starts cold.
## A reload never carries a reset to the wrong planet.
func test_other_planet_drops_the_anvil_state() -> void:
	GameState.flags = {ControlUnit.FLAG: {"planet": "anvil", "load": 1.0, "reset": 7.0}}
	var stored: Dictionary = GameState.flags[ControlUnit.FLAG]
	var rime: RefCounted = ControlUnit.new()
	rime.configure("rime", stored)
	assert_eq(rime.reset_left, 0.0, "no Anvil reset on Rime")
	assert_eq(rime.load_fraction, 0.0)
	var verdance: RefCounted = ControlUnit.new()
	verdance.configure("verdance", stored)
	assert_eq(verdance.module, "", "a mild world has no thermostat")
	assert_eq(verdance.reset_left, 0.0)


## Low resources over a long session: held boost, worst sky (noon, no rain) and the warmest night,
## with no Air Conditioner and with level 1 (0.65). The boost always returns within RESET_S, and the
## share of a 20 min boost-held session it is refused stays bounded.
func test_duty_cycle_with_low_resources() -> void:
	for resistance: float in [0.0, 0.65]:
		for day: float in [1.0, 0.0]:
			var t := _anvil()
			var resets := 0
			var refused := 0.0
			var longest := 0.0
			var run := 0.0
			var was := false
			for i: int in 60 * 1200:
				_tick(t, true, day, 0.0, false, resistance)
				if t.reset_left > 0.0:
					refused += DT
					run += DT
					longest = maxf(longest, run)
					if not was:
						resets += 1
				else:
					run = 0.0
				was = t.reset_left > 0.0
			print("[o228] AC resistance %.2f daylight %.0f: %d resets in 20 min of held boost, refused %.0f s (%.1f%%), longest %.2f s" % [resistance, day, resets, refused, refused / 12.0, longest])
			assert_lt(longest, ControlUnit.RESET_S + DT * 1.5)
			assert_gt(resets, 0, "the hazard is real without full protection")
	GameState.flags.erase(ControlUnit.FLAG)
	# Level 2 stops it outright, including a reset already running.
	var t2 := _anvil({"planet": "anvil", "load": 1.0, "reset": 7.0})
	_tick(t2, true, 1.0, 0.0, false, 1.0)
	assert_eq(t2.reset_left, 0.0)
	assert_eq(t2.load_fraction, 0.0)


## Pause: the thermostat is ticked only from Patch._physics_process -> _move. A paused tree runs
## no _physics_process for a Patch left at PROCESS_MODE_INHERIT, so a pause neither cools nor heats.
func test_pause_runs_no_thermostat_tick() -> void:
	var src: String = (load("res://player/patch.gd") as Script).source_code
	assert_eq(src.count("thermal.tick("), 1, "one call site")
	var at: int = src.find("thermal.tick(")
	var fn: int = src.rfind("\nfunc ", at)
	assert_eq(src.substr(fn + 1, src.find("(", fn) - fn - 1), "func _move", "called from _move")
	assert_eq(src.find("PROCESS_MODE_ALWAYS"), -1, "Patch never asks to run while paused")
	var lumi := Patch.new()
	add_child_autofree(lumi)
	assert_eq(lumi.process_mode, Node.PROCESS_MODE_INHERIT)
	get_tree().paused = true
	assert_false(lumi.can_process(), "no processing while paused")
	get_tree().paused = false
	assert_true(lumi.can_process())

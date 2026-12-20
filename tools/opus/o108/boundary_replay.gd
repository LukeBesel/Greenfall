extends "res://tools/opus/o108/mode_replay_f071.gd"
## O108 harness: one hub (HOME on world A, profile index 0) switching between ACTIVE play (the
## game's own SphereCrew.tick on its own cells, Haul Bugs selling through SphereCrew.cash ->
## GameState.add_crew_sale) and AWAY accounting (Lumi on world B: the game's own sim clock
## GameState._physics_process -> EventBus.sim_tick -> RemoteProgress.tick -> credit_elapsed ->
## add_away on every visited world that is not current, then RemoteProgress.arrive paying through
## GameState.add_away_cubes) at fractional timestamps.
##
## A departure is what CradleMode.switch_world does to this hub: bank() (credit_elapsed), the slot
## save (SphereCrew.to_dict through JSON), profile.current = B. A return: bank() on B, current = A,
## the crew rebuilt from its saved dict (the scene is new), RemoteProgress.arrive(crews).
##
## Stand-ins (stated in docs/opus/O108.md): OrbitCrews (no loaded globe; catch_up forwards to
## SphereWork.catch_up on the same grid and cells), the Telescope's one-line sim_tick handler, and
## the frame loop (the harness calls crew.tick and GameState._physics_process with the same delta).
##
## Independent ledger, kept by the harness from what it fed in, never from the game's counters:
##   sim seconds emitted while A was current / while B was current, crew seconds ticked on A,
##   frozen seconds (launch: sim runs, crew frozen), wallet split by credit kind, junk units.

class Crews extends OrbitCrews:
	var region_: PackedInt32Array
	var calls: Array[float] = []

	func catch_up(play_s: float, pace: float = 1.0) -> Dictionary:
		calls.append(play_s)
		var robots: Array = []
		for u: Dictionary in crew.robots():
			robots.append({"type": u["type"], "tier": u["tier"], "role": u["role"]})
		return SphereWork.catch_up(crew.grid, crew.cells, null, [{"cell": HOME, "robots": robots, "land_cells": region_}], play_s, "verdance", pace)


const STEP_S := 1.0 / GameState.SIM_HZ

var crews: Crews
var rng := RandomNumberGenerator.new()
var on_a := true
## Ledger (seconds).
var steps_on_a := 0  # sim steps emitted while A was current (count as away for B)
var steps_on_b := 0  # sim steps emitted while B was current (count as away for A)
var sim_on_a: float:
	get: return steps_on_a * STEP_S
var sim_on_b: float:
	get: return steps_on_b * STEP_S
var crew_s := 0.0  # seconds the crew on A was ticked
var frozen_s := 0.0  # launch freezes: sim ran, crew did not, A still current
var wall_s := 0.0  # every delta fed in
var steps := 0
## Ledger (money and units), from what arrive() returned.
var away_paid_s := 0.0
var away_units := 0.0
var away_cubes := 0.0
var landings := 0
var landings_paid := 0
var saved_crew: Dictionary = {}
var _tick_cb: Callable


func _init(p_host: Node, p_seed: int, cleaners: int = 3, haulers: int = 1) -> void:
	super(p_host, p_seed, cleaners, haulers)
	rng.seed = p_seed * 7919 + 1
	crews = Crews.new()
	crews.crew = crew
	crews.region_ = region
	host.add_child(crews)
	_tick_cb = func(dt: float) -> void: _on_sim(dt)
	EventBus.sim_tick.connect(_tick_cb)


func close() -> void:
	EventBus.sim_tick.disconnect(_tick_cb)
	crews.crew = null
	crews.free()
	super()


## automation/telescope.gd's handler, plus the harness's own count of where each step fell.
func _on_sim(dt: float) -> void:
	steps += 1
	if RemoteProgress.is_current_world(CradleMode.worlds()[0]):
		steps_on_a += 1
	else:
		steps_on_b += 1
	RemoteProgress.tick(dt)


## One frame of `dt` seconds: the game's sim clock, and the crew if Lumi is on A and not launching.
func step_frame(dt: float, crew_runs: bool) -> void:
	wall_s += dt
	GameState._physics_process(dt)
	if crew_runs:
		crew.tick(dt)
		crew_s += dt
	t += dt


## `seconds` of play in frames of random length (fractional, 8..50 ms), the crew working on A.
func play(seconds: float, crew_runs: bool = true) -> void:
	var left := seconds
	while left > 1e-9:
		var dt := minf(left, rng.randf_range(0.008, 0.05))
		step_frame(dt, crew_runs and on_a)
		left -= dt


func freeze(seconds: float) -> void:
	frozen_s += seconds
	play(seconds, false)


func depart() -> void:
	assert(on_a)
	RemoteProgress.credit_elapsed()  # CradleMode.bank()
	saved_crew = JSON.parse_string(JSON.stringify(crew.to_dict()))  # the slot save
	CradleMode.profile["current"] = 1
	on_a = false


## Back on A: the scene is new, so the crew comes from its save, then arrive() pays.
func come_back() -> Dictionary:
	assert(not on_a)
	RemoteProgress.credit_elapsed()  # CradleMode.bank() on B
	CradleMode.profile["current"] = 0
	on_a = true
	crew._left = {}  # a new scene's crew starts with no work targets; from_dict restores what the save has
	crew.from_dict(saved_crew)
	landings += 1
	var r: Dictionary = RemoteProgress.arrive(crews)
	if not r.is_empty():
		landings_paid += 1
		away_paid_s += float(r["elapsed"])
		away_units += float(r["units"])
		away_cubes += float(r["cubes"]) + float(r["waiting_value"])
	return r


## The wallet split: what arrive() paid (stats.remote_cubes) and everything else (crew sales).
func wallet() -> Dictionary:
	var total := GameState.get_currency("cubes").to_float()
	var remote := float(GameState.stats.get("remote_cubes", 0.0))
	return {"total": total, "remote": remote, "active": total - remote}


## Junk-unit gap with the away work included: taken from the ground minus everything that
## accounts for it. Between 0 and the 5% crumbs of finished cells when nothing is paid twice.
func gap_all() -> float:
	var h := held()
	var active_units: float = float(wallet()["active"]) / Hub.trade_mult() / unit_value
	return taken() - float(h["hopper"]) - float(h["lying"]) - float(h["forks"]) - active_units - away_units


func written_off() -> float:
	var clean := 0
	for c: int in region:
		clean += 0 if crew.cells.is_dirty(c) else 1
	return clean * SphereCells.CLEAN_LEFT * SphereWork.UNITS_PER_CELL

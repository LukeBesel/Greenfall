extends RefCounted
## [O108] Verbatim copy of tools/fable/f071/mode_replay.gd from fable/verdance-F071-b153c3f (5d8dc445),
## reused as the base of tools/opus/o108/boundary_replay.gd. Unchanged below this note.
## F071 harness: the same seeded cleanup run three ways (crew shown beside Lumi,
## crew as distant records, crew away on another planet) and with Lumi coming and
## going, so robots switch between a live body and a record in the middle of jobs.
##
## The crew, cells, work and sales are the game's own (SphereCrew.tick, SphereBot.step,
## SphereCrewSim.advance, SphereWork.catch_up). The harness only moves the focus and
## keeps a ledger in junk units:
##   units taken from the ground = hoppers + bales lying + bales on forks + sold
## and at every mode change of a robot checks its position, job, cargo and claim.

const HOME := 100
const RINGS := 5
const FRAME := 1.0 / 30.0

var host: Node
var crew: SphereCrew
var focus: Node3D
var region: PackedInt32Array
var start_units := 0.0
var unit_value := 1.0
var switches := 0
var problems: Array[String] = []
var worst_jump_m := 0.0
var worst_gap := 0.0
var t := 0.0


func _init(p_host: Node, p_seed: int, cleaners: int = 3, haulers: int = 1) -> void:
	host = p_host
	seed(p_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var grid := SphereGrid.for_freq(32, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	region = grid.cells_around(HOME, RINGS)
	for c: int in region:
		cells.state[c] = 0  # junk
		cells.set_junk(c, rng.randf_range(0.35, 1.0))
	JunkCube.planet_radius = grid.radius_m
	GameState.currencies = {"cubes": BigNum.from_float(0.0)}
	crew = SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	focus = Node3D.new()
	host.add_child(focus)
	crew.focus = focus
	away()
	for i: int in cleaners:
		crew.spawn("scoopie", 0, HOME, HOME)
	for i: int in haulers:
		crew.spawn("haulbug", 0, HOME, HOME)
	start_units = _on_ground()
	unit_value = CrewRate.units_value([{"type": "scoopie", "tier": 0}], 1.0)


func close() -> void:
	crew.free()
	focus.free()


func beside() -> void:
	focus.global_position = crew.surface.ground(crew.grid.centers[HOME])


func away() -> void:
	focus.global_position = crew.surface.ground(-crew.grid.centers[HOME])


func is_beside() -> bool:
	return crew._focus_dist(crew.grid.centers[HOME]) < 1.0


## One frame of the game: live bodies move, then the crew thinks.
func frame() -> void:
	var before: Array = []
	for u: Dictionary in crew.units:
		before.append(_state(u))
	var ledger_before := gap()
	for u: Dictionary in crew.units:
		if u["bot"] != null:
			(u["bot"] as SphereBot).set_process(false)
			(u["bot"] as SphereBot).step(FRAME)
	crew.tick(FRAME)
	t += FRAME
	for i: int in crew.units.size():
		var u: Dictionary = crew.units[i]
		var was: Dictionary = before[i]
		if (u["bot"] != null) != bool(was["live"]):
			switches += 1
			_check_switch(u, was, ledger_before)


func run(seconds: float) -> void:
	for n: int in roundi(seconds / FRAME):
		frame()


func _state(u: Dictionary) -> Dictionary:
	return {"live": u["bot"] != null, "dir": crew.unit_dir(u), "mode": str(u["mode"]), "job": int(u["job"]), "bale": int(u["bale"]),
		"hopper": float(u["hopper"]), "carry": (u["carry"] as Array).duplicate(), "goal": crew._has_goal(u)}


func _check_switch(u: Dictionary, was: Dictionary, ledger_before: float) -> void:
	var how := "%s %s at %.1f s" % [u["name"], "record to body" if u["bot"] != null else "body to record", t]
	var jump: float = crew.unit_dir(u).angle_to(was["dir"]) * crew.surface.radius
	worst_jump_m = maxf(worst_jump_m, jump)
	# One far step of travel at most (a record moves 0.25 s at a time).
	var allowed: float = float((u["rec"] as Dictionary).get("speed", 4.0)) * (crew.far_every + 2.0 * FRAME) + 0.05
	if u["bot"] != null:
		allowed = maxf(allowed, (u["bot"] as SphereBot).speed * (crew.far_every + 2.0 * FRAME) + 0.05)
	if jump > allowed:
		problems.append("%s: moved %.2f m in the switch (at most %.2f)" % [how, jump, allowed])
	if (u["carry"] as Array) != (was["carry"] as Array) and str(was["mode"]) not in ["to_bale", "to_depot"]:
		problems.append("%s: cargo changed %s to %s" % [how, was["carry"], u["carry"]])
	if int(was["job"]) >= 0 and int(u["job"]) != int(was["job"]) and (crew.cells.is_dirty(int(was["job"])) and str(u["mode"]) not in ["to_baler", "to_depot"] and float(u["hopper"]) < float(was["hopper"]) + 0.001 and str(u["idle"]) != "full"):
		# It still had this cell to finish and did not leave it to unload.
		if not crew._claimed.has(int(was["job"])) and int(u["job"]) < 0:
			problems.append("%s: dropped job %d (mode %s to %s, idle '%s')" % [how, was["job"], was["mode"], u["mode"], u["idle"]])
	if bool(was["goal"]) and str(u["mode"]) in ["go", "to_bale", "to_depot"] and not crew._has_goal(u) and jump < 0.01:
		problems.append("%s: lost its route in mode %s" % [how, u["mode"]])
	var after := gap()
	# A cell finished in this very frame writes off its last 5% (the 95% clear rule).
	if absf(after - ledger_before) > 0.01 and absf(after - ledger_before) < SphereCells.CLEAN_LEFT * SphereWork.UNITS_PER_CELL * 0.9:
		problems.append("%s: the ledger moved by %.3f units" % [how, after - ledger_before])


## Every unit still on the ground, also the last crumbs of a cell that counts as clean.
func _on_ground() -> float:
	var units := 0.0
	for c: int in region:
		units += crew.cells.junk[c] * SphereWork.UNITS_PER_CELL
	return units


func taken() -> float:
	return start_units - _on_ground()


## The same crew away on another planet for `seconds` (SphereWork.catch_up on a copy
## of the starting ground). Returns its units and cubes.
func offline(seconds: float) -> Dictionary:
	var robots: Array = []
	for u: Dictionary in crew.units:
		robots.append({"type": u["type"], "tier": u["tier"], "role": u["role"]})
	return SphereWork.catch_up(crew.grid, crew.cells, null, [{"cell": HOME, "robots": robots, "land_cells": region}], seconds)


func held() -> Dictionary:
	var hopper := 0.0
	var forks := 0.0
	for u: Dictionary in crew.units:
		hopper += float(u["hopper"])
		for v: float in u["carry"]:
			forks += v / unit_value
	var lying := 0.0
	for b: Dictionary in crew.bales:
		lying += float(b["value"]) / unit_value
	return {"hopper": hopper, "lying": lying, "forks": forks, "sold": crew.cashed / Hub.trade_mult() / unit_value}


## Units taken from the ground that nothing accounts for (negative: created).
func gap() -> float:
	var h := held()
	var g: float = taken() - float(h["hopper"]) - float(h["lying"]) - float(h["forks"]) - float(h["sold"])
	worst_gap = maxf(worst_gap, absf(g))
	return g


## Every claim has its robot and every working robot its claim.
func claims() -> String:
	var jobs: Dictionary = {}
	for u: Dictionary in crew.units:
		if int(u["job"]) >= 0:
			if jobs.has(int(u["job"])) and u["role"] != "haul":
				return "cell %d has two robots" % u["job"]
			jobs[int(u["job"])] = u["name"]
	for c: Variant in crew._claimed:
		if not jobs.has(int(c)):
			return "cell %d is claimed by %s, who is not working it" % [c, crew._claimed[c]]
	for b: Dictionary in crew.bales:
		var who := str(b.get("claimed", ""))
		if who == "":
			continue
		var found := false
		for u: Dictionary in crew.units:
			if str(u["name"]) == who and int(u["bale"]) == int(b["id"]):
				found = true
		if not found:
			return "bale %d is claimed by %s, who is not fetching it" % [b["id"], who]
	return ""


func summary() -> Dictionary:
	var h := held()
	var dirty := 0
	for c: int in region:
		dirty += 1 if crew.cells.is_dirty(c) else 0
	return {"taken": taken(), "cells_clean": region.size() - dirty, "written_off": (region.size() - dirty) * SphereCells.CLEAN_LEFT * SphereWork.UNITS_PER_CELL, "sold": h["sold"], "cubes": GameState.get_currency("cubes").to_float(),
		"lying": h["lying"], "forks": h["forks"], "hopper": h["hopper"], "gap": gap(), "switches": switches}

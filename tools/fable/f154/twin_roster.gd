extends RefCounted
## F154 | A saved roster in which two or more robots carry the same name, as older builds wrote
## and as planets other than Verdance still can (SphereCrew.generated_name only steps past a
## taken name on Verdance). The name is the crew's only worker identifier outside the roster
## order: bale claims, the "was called" table and the streamer's junk-ring centres use it.
##
## The same roster is played twice on the game's own SphereCrew, once as saved and once with the
## names made different and nothing else changed. With one random seed the two runs can differ
## only where a name is used as an identifier.

const HOME := 100
const HEX_M := 17.35
const DT := 0.1

class Streamer extends SphereStreamer:
	func has_centre(key: Variant) -> bool:
		return _centres.has(key)

	func centre_count() -> int:
		return _centres.size()


## A saved crew of `n` robots near the home yard, part loaded, where `twins` lists groups of
## roster positions that share one name.
static func roster(grid: SphereGrid, rng_seed: int, n: int, twins: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var near: PackedInt32Array = grid.cells_around(HOME, 2)
	var robots := []
	for i: int in n:
		var hauler := i % 3 == 2
		var d: Vector3 = grid.centers[near[rng.randi() % near.size()]]
		var carry := []
		if hauler:
			for k: int in rng.randi_range(0, 2):
				carry.append(snappedf(rng.randf_range(1.0, 3.0), 0.01))
		robots.append({"name": "%s-%02d" % [Fleet.NAMES[i % Fleet.NAMES.size()], i], "type": "haulbug" if hauler else "scoopie", "tier": 0,
			"hub": HOME, "dir": [d.x, d.y, d.z], "role": "haul" if hauler else "clean", "heading": [0, 0, 0],
			"hopper": 0.0 if hauler else snappedf(rng.randf_range(0.0, 0.6), 0.01), "carry": carry,
			"log": {"junk": snappedf(rng.randf_range(0.0, 40.0), 0.01), "bales": float(rng.randi_range(0, 9)), "hauled": float(rng.randi_range(0, 9))}})
	for group: Array in twins:
		for i: int in group:
			robots[i]["name"] = robots[int(group[0])]["name"]
	return JSON.parse_string(JSON.stringify({"v": 1, "robots": robots, "bales": [], "cashed": 0.0, "zones": {}, "zone_n": {}, "hub_log": {}}))


## The same roster with every repeated name made different (a suffix, nothing else).
static func renamed(saved: Dictionary) -> Dictionary:
	var out: Dictionary = saved.duplicate(true)
	var seen := {}
	for r: Dictionary in out["robots"]:
		var nm := str(r["name"])
		seen[nm] = int(seen.get(nm, 0)) + 1
		if int(seen[nm]) > 1:
			r["name"] = "%s~%d" % [nm, seen[nm]]
	return out


static func names(saved: Dictionary) -> Array:
	var out := []
	for r: Dictionary in saved["robots"]:
		out.append(str(r["name"]))
	return out


## A yard with junk in rings 2 and 3 and the roster loaded. {crew, grid, cells, streamer, area}.
static func build(host: Node, grid: SphereGrid, saved: Dictionary, crew_script: Script = null) -> Dictionary:
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(cell: int) -> Vector3: return grid.centers[cell]
	var streamer := Streamer.new()
	host.add_child(streamer)
	var crew: SphereCrew = crew_script.new() if crew_script != null else SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface), streamer)
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.rings = maxi(crew.rings, 4)
	var lumi := Node3D.new()
	crew.add_child(lumi)
	lumi.global_position = surface.ground(grid.centers[HOME])
	crew.focus = lumi
	var area: PackedInt32Array = grid.cells_around(HOME, crew.rings + 3)
	var home := grid.centers[HOME]
	for cell: int in area:
		var rings := int(round(home.angle_to(grid.centers[cell]) * grid.radius_m / HEX_M))
		if rings < 2 or rings > 3:
			cells.set_junk(cell, 0.0)
			cells.set_state(cell, 1)
	crew.from_dict(saved)
	return {"crew": crew, "grid": grid, "cells": cells, "streamer": streamer, "area": area}


static func drop(w: Dictionary) -> void:
	(w["crew"] as SphereCrew).free()
	(w["streamer"] as Node).free()


static func cubes_per_unit() -> float:
	return CrewRate.units_value([{"type": "scoopie", "tier": 0}], 1.0)


## Everything the crew holds, in cubes at bale value (the F080 ledger).
## taken = hoppers + bales + cargo + sold must keep its starting gap; ground + taken stays put.
static func ledger(w: Dictionary) -> Dictionary:
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var k := cubes_per_unit()
	var out := {"ground": 0.0, "taken": 0.0, "hoppers": 0.0, "bales": 0.0, "cargo": 0.0, "sold": crew.cashed / Hub.trade_mult(), "dirty": 0}
	for cell: int in w["area"]:
		out["dirty"] += 1 if cells.is_dirty(cell) else 0
		out["ground"] += crew.junk_left(cell) * crew.units_per(cell) * k
	for u: Dictionary in crew.units:
		out["hoppers"] += float(u["hopper"]) * k
		out["taken"] += float(u["log"]["junk"]) * k
		for v: Variant in u["carry"]:
			out["cargo"] += float(v)
	for b: Dictionary in crew.bales:
		out["bales"] += float(b["value"])
	out["gap"] = out["hoppers"] + out["bales"] + out["cargo"] + out["sold"] - out["taken"]
	out["total"] = out["ground"] + out["taken"]
	return out


## One line per robot: where it is and what it holds. Names are left out so two runs compare.
static func signature(w: Dictionary) -> Array:
	var crew: SphereCrew = w["crew"]
	var s := []
	for u: Dictionary in crew.units:
		s.append("%s/%d/%d/%.3f/%d" % [u["mode"], int(u["job"]), int(u["bale"]), float(u["hopper"]), (u["carry"] as Array).size()])
	s.append("bales %d cashed %.3f" % [crew.bales.size(), crew.cashed])
	return s


## Plays `ticks` of 0.1 s. Returns what was seen:
##   trace      the signature every 10th tick
##   starved    robot-ticks in which a near robot was driving or working with no junk-ring centre
##   shared     ticks in which two robots held the same bale or the same hex
##   gap_drift  the most the ledger's gap moved from its starting value
static func play(w: Dictionary, ticks: int, key_of: Callable) -> Dictionary:
	var crew: SphereCrew = w["crew"]
	var streamer: Streamer = w["streamer"]
	seed(154)
	var first := ledger(w)
	var out := {"trace": [], "starved": 0, "busy": 0, "shared": 0, "gap_drift": 0.0, "total_drift": 0.0}
	for t: int in ticks:
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(DT)
		crew.tick(DT)
		var jobs := {}
		var held := {}
		for u: Dictionary in crew.units:
			if u["bot"] != null and (u["mode"] == "work" or u["mode"] == "go"):
				out["busy"] += 1
				if not streamer.has_centre(key_of.call(u)):
					out["starved"] += 1
			if int(u["job"]) >= 0:
				if jobs.has(int(u["job"])):
					out["shared"] += 1
				jobs[int(u["job"])] = true
			if int(u["bale"]) >= 0:
				if held.has(int(u["bale"])):
					out["shared"] += 1
				held[int(u["bale"])] = true
		if t % 10 == 9:
			(out["trace"] as Array).append(signature(w))
			var now := ledger(w)
			out["gap_drift"] = maxf(out["gap_drift"], absf(float(now["gap"]) - float(first["gap"])))
			out["total_drift"] = maxf(out["total_drift"], absf(float(now["total"]) - float(first["total"])))
	out["end"] = ledger(w)
	return out


## The first trace row at which two runs differ (-1 when they never do).
static func first_split(a: Array, b: Array) -> int:
	for i: int in mini(a.size(), b.size()):
		if a[i] != b[i]:
			return i
	return -1

extends GutTest
## [opus O160] Collected Parts never multiply after finder search, Lumi salvage, reload and travel.
##
## Real production calls: SphereCrew (finder + two Scoopies, their own work loops, claims, to_dict /
## from_dict), SliceOrbit.on_hex_clean (crew wiring by_lumi=false as planet/orbit/orbit_crews.gd;
## Lumi's became_clean branch by_lumi=true), HexSalvage, GameState wallet (Parts whole + carry),
## SphereCells.to_dict / apply_dict. Harness of opus/O106 (tests/test_opus_106.gd @ origin/opus/O106):
## level-5 grid, terrain seed 7, field seed 17, field = null for the crew (far work_cell path).
## Two worlds (A, B) on separate cells; "travel" saves the current world as the game's save does
## (cells, crew, orbit through JSON) and loads the other; "reload" saves and loads the same world.
## Parts are one wallet across worlds (CampaignParts on the profile), kept through JSON here.
## Independent ledger: per world the set of cells a finder search paid for and the set of cells
## Lumi's salvage paid for, and the salvage fraction; every Parts change is attributed.

const HUB := 100
const FINDER_YIELD := 2.0  # 2 x (1 + far_restored()), no far base restored in this fixture

var _g: SphereGrid
var _t: SphereTerrain
var _saved: Array = []
# Live world
var cells: SphereCells
var crew: SphereCrew
var orbit: SliceOrbit
var here: String = "A"
# Saved worlds: name -> {cells, crew, orbit}
var disk: Dictionary = {}
# Ledger
var searched_once: Dictionary = {}  # "A:123" -> pays
var lumi_paid: Dictionary = {}      # "A:123" -> true
var salv_acc: Dictionary = {"A": 0.0, "B": 0.0}
var ledger_parts: float = 0.0
var stats := {"finder": 0, "lumi_first": 0, "lumi_repeat": 0, "reload": 0, "travel": 0, "crew_cleans": 0}


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_saved = [GameState.currencies, GameState.orbit, GameState.stats.duplicate(true), GameState.flags, PlanetCfg.current]
	GameState.currencies = {"parts": BigNum.zero(), "cubes": BigNum.zero()}
	GameState.orbit = {"hexes_paid": {}}
	GameState.stats = {"hexes_cleaned": 0.0, "hubs_woken": 1.0}  # per_hex 1.5: a fraction to carry
	GameState.flags = {}
	PlanetCfg.current = "verdance"
	here = "A"
	disk = {}
	searched_once = {}
	lumi_paid = {}
	_crew_done = {}
	salv_acc = {"A": 0.0, "B": 0.0}
	ledger_parts = 0.0
	stats = {"finder": 0, "lumi_first": 0, "lumi_repeat": 0, "reload": 0, "travel": 0, "crew_cleans": 0}
	crew = null


func after_each() -> void:
	GameState.currencies = _saved[0]
	GameState.orbit = _saved[1]
	GameState.stats = _saved[2]
	GameState.flags = _saved[3]
	PlanetCfg.current = _saved[4]


func _build(c: SphereCells, crew_dict: Dictionary) -> void:
	if crew != null and is_instance_valid(crew):
		crew.queue_free()
	cells = c
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(cc: int) -> Vector3: return _g.centers[cc]
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[HUB])
	crew.focus = lumi
	orbit = autofree(SliceOrbit.new())
	orbit.w = autofree(Node3D.new())
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.cells = cells
	orbit.globe.field = SphereField.new(_g, _t, cells, 17)
	crew.cell_cleaned.connect(func(cc: int) -> void:
		stats.crew_cleans += 1
		orbit.on_hex_clean(cc, true, {"bonus": 0.0, "parts": 0}))
	if crew_dict.is_empty():
		crew.spawn("finder", 0, HUB, HUB)
		crew.spawn("scoopie", 0, HUB, HUB)
		crew.spawn("scoopie", 0, HUB, HUB)
	else:
		crew.from_dict(crew_dict)


func _parts() -> float:
	return GameState.get_currency("parts").to_float() + float(GameState.flags.get("whole_carry", {}).get("parts", 0.0))


func _save_here() -> void:
	disk[here] = {"cells": JSON.parse_string(JSON.stringify(cells.to_dict())),
		"crew": JSON.parse_string(JSON.stringify(crew.to_dict())),
		"orbit": JSON.parse_string(JSON.stringify(GameState.orbit))}


## Loads world `name` from disk (or a new world), the way Continue / landing restore a slot.
func _load(name: String) -> void:
	here = name
	var c := SphereCells.new(_g.cell_count())
	if disk.has(name):
		assert_true(c.apply_dict(disk[name]["cells"]), "cells load")
		GameState.orbit = (disk[name]["orbit"] as Dictionary).duplicate(true)
		_build(c, disk[name]["crew"])
	else:
		GameState.orbit = {"hexes_paid": {}}
		_build(c, {})
	# The wallet: Parts are the profile's, through JSON as the receipt is.
	var cur := {}
	for k: String in GameState.currencies:
		cur[k] = (GameState.currencies[k] as BigNum).serialize()
	cur = JSON.parse_string(JSON.stringify(cur))
	for k: String in cur:
		GameState.currencies[k] = BigNum.from_serialized(cur[k])
	GameState._keep_whole("parts")


func _run(seconds: float) -> void:
	var before: Dictionary = crew.searched.duplicate()
	var p0 := _parts()
	var dt := 0.1
	for i: int in int(seconds / dt):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		var s0: int = crew.searched.size()
		var q0 := _parts()
		crew.tick(dt)
		var gained := _parts() - q0
		var new_cells: Array = []
		for c: Variant in crew.searched:
			if not before.has(c):
				new_cells.append(c)
				before[c] = true
		for c: Variant in new_cells:
			var key := "%s:%d" % [here, int(c)]
			searched_once[key] = int(searched_once.get(key, 0)) + 1
			ledger_parts += FINDER_YIELD
			stats.finder += 1
		assert_almost_eq(gained, FINDER_YIELD * new_cells.size(), 1e-6, "every Part in a crew tick is one new search")


## Lumi finishes block c (SliceOrbit.collect_piece's became_clean branch, as opus/O106).
func _lumi(c: int) -> void:
	cells.set_junk(c, 0.0)
	var key := "%s:%d" % [here, c]
	var rep := {"bonus": 0.0, "parts": 0}
	orbit.on_hex_clean(c, false, rep, true)
	var first: bool = not lumi_paid.has(key)
	# A crew may have finished it first: hexes_paid then already holds it (crew clears pay no Parts).
	if first and int(rep.parts) == 0 and _crew_first(c):
		lumi_paid[key] = true
		return
	if first:
		lumi_paid[key] = true
		var acc: float = float(salv_acc[here]) + HexSalvage.per_hex()
		var whole: int = int(floor(acc))
		salv_acc[here] = acc - whole
		assert_eq(int(rep.parts), whole, "salvage on a first clean")
		ledger_parts += whole
		stats.lumi_first += 1
	else:
		assert_eq(int(rep.parts), 0, "a block Lumi already cleaned never pays again (%s)" % key)
		stats.lumi_repeat += 1


var _crew_done: Dictionary = {}


func _crew_first(c: int) -> bool:
	return _crew_done.has("%s:%d" % [here, c])


func _walk(seed_value: int, steps: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_load("A")
	crew.cell_cleaned.connect(func(cc: int) -> void: _crew_done["%s:%d" % [here, cc]] = true)
	var ring: PackedInt32Array = _g.cells_around(HUB, 4)
	for step: int in steps:
		var op := rng.randi_range(0, 9)
		if op <= 3:
			_run(rng.randf_range(2.0, 40.0))
		elif op <= 6:
			var c: int = ring[rng.randi_range(0, ring.size() - 1)]
			if c != HUB:
				_lumi(c)
		elif op == 7 or op == 8:
			_save_here()
			_load(here)
			crew.cell_cleaned.connect(func(cc: int) -> void: _crew_done["%s:%d" % [here, cc]] = true)
			stats.reload += 1
		else:
			_save_here()
			_load("B" if here == "A" else "A")
			crew.cell_cleaned.connect(func(cc: int) -> void: _crew_done["%s:%d" % [here, cc]] = true)
			stats.travel += 1
		assert_almost_eq(_parts(), ledger_parts, 1e-6, "seed %d step %d: Parts = ledger" % [seed_value, step])
		assert_almost_eq(float(GameState.orbit.get("salvage_acc", 0.0)), float(salv_acc[here]), 1e-9, "salvage fraction stays with its world")
	var both := 0
	for k: String in searched_once:
		if lumi_paid.has(k):
			both += 1
	gut.p("O160 seed %d: blocks paid by both the finder's search and Lumi's salvage (once each, Codex O106): %d" % [seed_value, both])
	var twice := 0
	for k: String in searched_once:
		if int(searched_once[k]) > 1:
			twice += 1
	gut.p("O160 seed %d: %s; finder blocks %d, Lumi blocks %d, a block searched twice: %d, Parts %.3f = ledger %.3f" % [
		seed_value, str(stats), searched_once.size(), lumi_paid.size(), twice, _parts(), ledger_parts])
	assert_eq(twice, 0, "no block is ever searched (paid) twice, across reloads and travel")


func test_walk_seed_160() -> void:
	_walk(160, 120)


func test_walk_seed_1601() -> void:
	_walk(1601, 120)


func test_walk_seed_16001_long() -> void:
	_walk(16001, 300)

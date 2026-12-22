extends GutTest
## Planting and watering as robot jobs (robots/sphere/crew_tending.gd): a cleaned hex is planted, then
## watered, and its level (the ground's green) goes up at each. Near and far crews, saves mid job,
## robots without work of their own, and Multibots changing jobs.

const HUB: int = 100
const PATCH: int = 7  # clean hexes round the start

var _g: SphereGrid
var _t: SphereTerrain
var _before: Dictionary


class BallView:
	extends RefCounted
	func set_life(_id: int, _life: float) -> void:
		pass


## The crew's cells as the garden and the hex levels read them.
class BallField:
	extends HexField
	var cells: SphereCells
	func _init(p_cells: SphereCells) -> void:
		super(1, 10.0, 5)
		cells = p_cells
		hex_hub.resize(cells.n)
		hex_hub.fill(0)
	func hex_count() -> int:
		return cells.n
	func is_water(i: int) -> bool:
		return cells.state[i] == 5
	func is_clean(i: int) -> bool:
		return cells.state[i] == 1
	func neighbors(_i: int) -> PackedInt32Array:
		return PackedInt32Array()


## Eight soil slots round each cell's centre, made on demand.
class BallGarden:
	extends Garden
	var ball: SphereGrid
	var ground: SphereSurface
	func ensure_hex(hid: int) -> void:
		if hid < 0 or hex_slots.has(hid) or world.field.is_water(hid):
			return
		var ids := PackedInt32Array()
		var up: Vector3 = ball.centers[hid]
		for k: int in 8:
			ids.append(slot_pos.size())
			var side := SphereMath.any_perpendicular(up).rotated(up, TAU * k / 8.0)
			slot_pos.append(ground.ground(SphereMath.advance(up, side, 4.0 / ground.radius)[0]))
			slot_hex.append(hid)
			slot_species.append(-1)
			slot_stage.append(0)
			slot_progress.append(0.0)
			slot_water.append(0.0)
			slot_yaw.append(0.0)
		hex_slots[hid] = ids
	func _update_inst(_s: int) -> void:
		pass


class BallWorld:
	extends Node
	var field: HexField
	var view := BallView.new()
	var planet: PlanetData
	var slice_cells := PackedInt32Array()
	var garden: Garden
	var hex_levels: HexLevels


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_before = GameState.to_dict()
	GameState.world = {}
	AutoGrow.force = 1


func after_each() -> void:
	GameState.from_dict(_before)
	AutoGrow.force = -1


## `dirty`: the rest of the globe has junk. Lumi stands at the hub, or on the far side (`far`).
func _make(dirty: bool = false, far: bool = false) -> Dictionary:
	var cells := SphereCells.new(_g.cell_count())
	var patch: PackedInt32Array = _g.cells_around(HUB, 1)
	for c: int in cells.n:
		if not dirty or patch.has(c):
			cells.junk[c] = 0.0
			cells.state[c] = 1
	if not dirty:
		for c: int in cells.n:
			if not patch.has(c):
				cells.level[c] = 5  # long since green: nothing to plant there
	cells.refresh_all()
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var w := BallWorld.new()
	w.field = BallField.new(cells)
	w.planet = PlanetData.new(5, 3, 10.0)  # only so the garden can write its cell: all share cell 0
	w.planet.generate()
	w.slice_cells.resize(cells.n)
	add_child_autofree(w)
	var garden := BallGarden.new()
	garden.ball = _g
	garden.ground = surface
	garden.world = w
	garden.cfg = AutoGrow.data()
	garden.species = garden.cfg["species"]
	for s: Dictionary in garden.species:
		garden._sp_weight_sum += float(s.get("weight", 1.0))
	garden.set_process(false)
	w.garden = garden
	w.add_child(garden)
	var hl := HexLevels.new()
	hl.world = w
	hl.celebrate = false
	hl.sparse = true
	w.hex_levels = hl
	w.add_child(hl)
	hl.setup()
	hl.set_process(false)
	for c: int in patch:
		hl.levels[c] = 1
		cells.level[c] = 1
	var follow := func(hid: int, lvl: int) -> void: cells.set_level(hid, lvl)
	EventBus.hex_level_changed.connect(follow)
	w.tree_exiting.connect(func() -> void: EventBus.hex_level_changed.disconnect(follow))
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.world = w
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.depot_points[HUB] = _g.centers[HUB]
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[HUB] * (-1.0 if far else 1.0))
	crew.focus = lumi
	return {"cells": cells, "crew": crew, "world": w, "patch": patch, "surface": surface}


func _run(w: Dictionary, seconds: float, dt: float = 0.1) -> void:
	var crew: SphereCrew = w["crew"]
	for i: int in int(seconds / dt):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)
		if i % 10 == 0:
			(w["world"] as BallWorld).hex_levels._sample_all()


func _count(crew: SphereCrew, patch: PackedInt32Array, at_least: int) -> int:
	var n := 0
	for c: int in patch:
		n += 1 if crew.tending.steps(c) >= at_least else 0
	return n


func test_a_clean_hex_is_planted_then_watered_and_turns_green() -> void:
	var w := _make()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var patch: PackedInt32Array = w["patch"]
	var cubes := GameState.get_currency("cubes").to_float()
	var bare := CellVerdure.target_of(cells.state[patch[0]], cells.level[patch[0]], 0)
	crew.spawn("seedling", 0, HUB)
	_run(w, 420.0)
	assert_eq(_count(crew, patch, CrewTending.PLANT_STEPS), patch.size(), "the planter did every clean hex")
	assert_eq(_count(crew, patch, CrewTending.PLANT_STEPS + 1), 0, "and watered none")
	for c: int in patch:
		assert_eq(cells.level[c], 2, "a planted hex is Grassy")
	var grassy := CellVerdure.target_of(cells.state[patch[0]], cells.level[patch[0]], 0)
	crew.spawn("drip", 0, HUB)
	_run(w, 420.0)
	assert_eq(_count(crew, patch, CrewTending.DONE), patch.size(), "the waterer did every planted hex")
	for c: int in patch:
		assert_gte(cells.level[c], 3, "a watered hex is Blooming")
	var blooming := CellVerdure.target_of(cells.state[patch[0]], cells.level[patch[0]], 0)
	assert_true(bare < grassy and grassy < blooming, "greener at each step: %.2f %.2f %.2f" % [bare, grassy, blooming])
	var pay := CrewTending.num("plant_cubes", 0.0) + CrewTending.num("water_cubes", 0.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float() - cubes, pay * patch.size(), 0.01, "paid once per hex and job")
	assert_eq(int(GameState.stats.get("crew_planted", 0)), patch.size())
	assert_eq(int(GameState.stats.get("crew_watered", 0)), patch.size())


func test_a_waterer_has_nothing_before_the_planter_and_says_so() -> void:
	var w := _make()
	var crew: SphereCrew = w["crew"]
	var u := crew.spawn("drip", 0, HUB)
	_run(w, 20.0)
	assert_eq(str(u["idle"]), "nothing to water")
	assert_eq(int(u["job"]), -1)


func test_without_own_work_it_helps_clean_and_goes_back_to_its_job() -> void:
	var w := _make(true)
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var u := crew.spawn("drip", 0, HUB)
	_run(w, 30.0)
	assert_eq(SphereCrew.task(u), "clean", "nothing planted: it cleans")
	assert_true(cells.is_dirty(int(u["job"])))
	assert_eq(str(u["role"]), "water", "it is still a waterer")
	assert_string_contains(CrewTalk.line(crew, u), "Nothing to water yet")
	crew.tending.tended[HUB] = CrewTending.PLANT_STEPS
	_run(w, 10.0)
	assert_eq(int(u["job"]), HUB, "a planted hex calls it back")
	assert_eq(SphereCrew.task(u), "water")
	_run(w, 120.0)
	assert_eq(crew.tending.steps(HUB), CrewTending.DONE)


func test_a_far_crew_does_the_same_work() -> void:
	var w := _make(false, true)
	var crew: SphereCrew = w["crew"]
	var u := crew.spawn("seedling", 0, HUB)
	crew.spawn("drip", 0, HUB)
	_run(w, 700.0, 0.5)
	assert_null(u["bot"], "no body so far away")
	assert_eq(_count(crew, w["patch"], CrewTending.DONE), PATCH)
	for c: int in w["patch"]:
		assert_gte((w["cells"] as SphereCells).level[c], 3)


func test_a_save_in_the_middle_of_a_job_goes_on_and_never_pays_twice() -> void:
	var w := _make()
	var crew: SphereCrew = w["crew"]
	var cubes := GameState.get_currency("cubes").to_float()
	crew.spawn("seedling", 0, HUB)
	var d := crew.spawn("drip", 0, HUB)
	for i: int in 400:
		_run(w, 1.0)
		var part := false
		for c: int in w["patch"]:
			part = part or crew.tending.steps(c) in [5, 6, 7]
		if part:
			break
	var steps := crew.tending.tended.duplicate()
	var tank := float(d["water"])
	assert_lt(tank, crew._tank(d), "it has used some water")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	crew.from_dict(saved)
	assert_eq(crew.tending.tended, steps, "each hex is as far as it was")
	assert_almost_eq(float(crew.robots()[1]["water"]), tank, 0.01, "and so is the tank")
	_run(w, 800.0)
	assert_eq(_count(crew, w["patch"], CrewTending.DONE), PATCH)
	var pay := CrewTending.num("plant_cubes", 0.0) + CrewTending.num("water_cubes", 0.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float() - cubes, pay * PATCH, 0.01)


func test_an_old_save_loads_without_the_new_keys() -> void:
	var w := _make()
	var crew: SphereCrew = w["crew"]
	crew.spawn("scoopie", 0, HUB)
	var saved := crew.to_dict()
	saved.erase("tended")
	crew.from_dict(saved)
	assert_eq(crew.robots().size(), 1)
	assert_true(crew.tending.tended.is_empty())
	saved["tended"] = {"cells": [HUB, "x", -4], "steps": [2, 3]}
	crew.from_dict(saved)
	assert_eq(crew.tending.tended, {HUB: 2}, "broken entries are left out")


func test_grown_ground_and_lakes_are_left_alone() -> void:
	var w := _make()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var patch: PackedInt32Array = w["patch"]
	cells.state[patch[1]] = 5
	cells.level[patch[2]] = 4
	crew.spawn("seedling", 0, HUB)
	var wet := 0
	for i: int in 300:
		_run(w, 1.0)
		for u: Dictionary in crew.robots():
			wet += 1 if cells.state[crew.unit_cell(u)] == 5 else 0
	assert_eq(wet, 0, "never on the lake")
	assert_eq(crew.tending.steps(patch[1]), 0)
	assert_eq(crew.tending.steps(patch[2]), 0, "nature was there first")
	assert_eq(_count(crew, patch, CrewTending.PLANT_STEPS), PATCH - 2)


func test_a_multibot_takes_any_job_and_a_specialist_only_its_own() -> void:
	var w := _make()
	var crew: SphereCrew = w["crew"]
	var m := crew.spawn("multibot", 0, HUB)
	var s := crew.spawn("scoopie", 0, HUB)
	assert_eq(crew.set_job(s, "plant"), "only")
	assert_eq(str(s["role"]), "clean")
	assert_eq(crew.set_job(m, "plant"), "")
	_run(w, 60.0)
	assert_gt(_count(crew, w["patch"], 1), 0, "it plants")
	assert_eq(crew.set_job(m, "water"), "")
	_run(w, 90.0)
	assert_gt(_count(crew, w["patch"], CrewTending.PLANT_STEPS + 1), 0, "then waters what it planted")
	m["carry"] = [{"value": 1.0}]
	assert_eq(crew.set_job(m, "clean"), "busy", "bales on its forks first")
	m["carry"] = []
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	assert_eq(str(crew.robots()[0]["role"]), "water", "the job is saved")


func test_painted_ground_is_planted_first() -> void:
	var w := _make()
	var crew: SphereCrew = w["crew"]
	var pick: int = (w["patch"] as PackedInt32Array)[4]
	crew.set_zone_cell("plant", pick, true)
	crew.spawn("seedling", 0, HUB)
	_run(w, 45.0)
	assert_gt(crew.tending.steps(pick), 0)
	_run(w, 400.0)
	assert_eq(_count(crew, w["patch"], CrewTending.PLANT_STEPS), PATCH, "then the rest")


func test_one_press_in_the_command_view_gives_a_multibot_the_next_job() -> void:
	var w := _make()
	var crew: SphereCrew = w["crew"]
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.crew = crew
	cmd.surface = w["surface"]
	var m := crew.spawn("multibot", 0, HUB)
	var seen: Array[String] = []
	for i: int in 4:
		cmd.next_job(m)
		seen.append(str(m["role"]))
		assert_string_contains(cmd.dispatch_hint, tr(str(CommandOverlay.ROLE_NAME[m["role"]])))
	assert_eq(seen, ["haul", "plant", "water", "clean"] as Array[String])
	var s := crew.spawn("scoopie", 0, HUB)
	cmd.next_job(s)
	assert_eq(str(s["role"]), "clean")
	assert_string_contains(cmd.dispatch_hint, tr("%s has one job. A Multibot can change jobs.") % tr("Scoopie"))
	assert_not_null(SphereCommand.job_binding(false), "a key is free for it")
	assert_false(Settings.same_event(SphereCommand.job_binding(false), SphereCommand.pin_binding(false)))


func test_the_allocation_board_moves_multibots_on_the_globe() -> void:
	var w := _make()
	var crew: SphereCrew = w["crew"]
	var fleet: SphereFleet = autofree(SphereFleet.new())
	fleet.crew = crew
	for i: int in 3:
		crew.spawn("multibot", 0, HUB)
	assert_eq(fleet.allocation(), {"clean": 3, "haul": 0, "plant": 0, "water": 0})
	assert_true(fleet.move_job("clean", "plant"))
	assert_eq(int(fleet.allocation()["plant"]), 1)
	assert_false(fleet.move_job("water", "plant"), "nobody waters")
	fleet.apply_preset(0.34, 0.33)
	assert_eq(fleet.allocation(), {"clean": 1, "haul": 0, "plant": 1, "water": 1})


func test_a_watered_hex_is_lush_minutes_before_nature() -> void:
	var w := _make()
	var crew: SphereCrew = w["crew"]
	var hl: HexLevels = (w["world"] as BallWorld).hex_levels
	var garden: Garden = (w["world"] as BallWorld).garden
	var done: int = w["patch"][0]
	var alone: int = w["patch"][1]
	for c: int in [done, alone]:  # the same plants, one watered by a robot
		garden.tend_sow(c, 1.0)
	crew.tending.tended[done] = CrewTending.PLANT_STEPS
	crew.tending.tended[alone] = CrewTending.DONE
	crew.spawn("drip", 0, HUB)
	_run(w, 200.0)
	assert_gte(hl.level_of(done), 4, "Lush")
	assert_lt(hl.level_of(alone), 4)

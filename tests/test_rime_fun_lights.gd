extends GutTest
## Rime's low northern lights (planet/planets/rime/fun/lights.gd): only at night, about two minutes, and
## the robots in sight look up together and then go on exactly where they were.

const Lights := preload("res://planet/planets/rime/fun/lights.gd")
const FLAG := "rime_fun_lights"


class World extends Node3D:
	var patch: Node3D
	var interactables: Interactables
	var sky_director: SkyDirector


class Lake extends Node3D:
	var _o := Vector3.ZERO
	var done: bool = true
	var saved: Dictionary = {}


var _grid: SphereGrid
var _terrain: SphereTerrain
var _cells: SphereCells
var _crew: SphereCrew
var _w: World
var _p: Node3D


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)
	_terrain = SphereTerrain.new(_grid, 7)


func before_each() -> void:
	GameState.flags.erase(FLAG)
	_cells = SphereCells.new(_grid.cell_count())
	var surface := SphereSurface.new(_grid.radius_m)
	surface.height_fn = _terrain.height
	surface.cell_fn = func(q: Vector3, _h: int) -> int: return _grid.cell_at(q)
	surface.center_fn = func(c: int) -> Vector3: return _grid.centers[c]
	_crew = SphereCrew.new()
	_crew.visuals = false
	add_child_autofree(_crew)
	_crew.set_process(false)
	_crew.setup(_grid, _cells, null, surface, SphereSwarm.new(surface))
	_crew.hub_cell = 100
	_crew.depot_cell = 100
	_w = World.new()
	add_child_autofree(_w)
	_w.interactables = Interactables.new()
	_w.add_child(_w.interactables)
	_w.patch = Node3D.new()
	_w.add_child(_w.patch)
	_w.patch.global_position = surface.ground(_grid.centers[100])
	_crew.focus = _w.patch
	_w.sky_director = SkyDirector.new()
	_w.add_child(_w.sky_director)
	_w.sky_director.set_process(false)
	_w.sky_director.daylight = 0.0
	_w.sky_director.time_of_day = 0.95
	_p = Lights.new()
	_p.call("setup", "lights", {"hubs": [Vector3.UP], "grid": _grid, "terrain": _terrain, "cells": _cells}, null)
	_w.add_child(_p)
	_p.set_process(false)
	_p.call("open_in", _w, {})


func after_each() -> void:
	GameState.flags.erase(FLAG)


func _run(seconds: float, dt: float = 0.1) -> void:
	for i: int in int(seconds / dt):
		for u: Dictionary in _crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		_crew.tick(dt)
		if i % 3 == 0:
			_p.call("_tend")
		_p.call("_live", dt)


func _claims() -> Array:
	var own: Array = []
	for u: Dictionary in _crew.robots():
		if int(u["job"]) >= 0:
			own.append(int(u["job"]))
	own.sort()
	return own


func test_only_in_full_night_and_never_by_the_opened_lake() -> void:
	assert_true(_p.call("can_start"))
	_w.sky_director.daylight = 0.6
	assert_false(_p.call("can_start"), "not by day")
	_w.sky_director.daylight = 0.0
	_w.sky_director.time_of_day = 0.22
	assert_false(_p.call("can_start"), "not with the morning coming")
	_w.sky_director.time_of_day = 0.05
	_w.sky_director.snow = 1.0
	assert_false(_p.call("can_start"), "not behind snow")
	_w.sky_director.snow = 0.0
	var lake := Lake.new()
	lake.add_to_group("rime_finish")
	lake._o = _w.patch.global_position
	add_child_autofree(lake)
	assert_false(_p.call("can_start"), "the great moment keeps its own lights")


func test_two_minutes_then_everything_is_gone() -> void:
	watch_signals(_p)
	assert_true(_p.call("start"))
	assert_false(_p.call("can_start"))
	_run(40.0)
	assert_almost_eq(float(_p.get("strength")), 1.0, 0.01)
	assert_gt(_w.sky_director.night_tint.a, 0.1)
	_run(81.0)
	assert_signal_emitted_with_parameters(_p, "ended", [true])
	await wait_process_frames(2)
	assert_eq(_p.get_child_count(), 0)
	assert_eq(_w.sky_director.night_tint, Color(0, 0, 0, 0), "the air is given back as it was")
	assert_eq(int(GameState.flags[FLAG]["seen"]), 1)


func test_robots_look_up_together_and_go_back_to_the_same_work() -> void:
	for i: int in 4:
		_crew.spawn("scoopie", 0, _grid.cells_around(100, 1)[i + 1])
	_run(6.0)
	_p.call("start")
	_run(8.5)
	var was: Array = []
	for u: Dictionary in _crew.robots():
		was.append([u["mode"], int(u["job"])])
		assert_true(str(u["mode"]) in ["go", "work"], "at work before")
	var claims: Array = _claims()
	_run(1.0)
	var watching: Dictionary = _p.get("watching")
	assert_eq(watching.size(), 4, "all four stop")
	for c: int in claims:
		assert_true(_crew.is_claimed(c), "nobody takes their work")
	_run(8.0)
	var to: Vector3 = -(_p.get("_frame") as Basis).z
	for u: Dictionary in _crew.robots():
		var b: SphereBot = u["bot"]
		assert_eq(str(u["mode"]), "idle")
		assert_lt(b.moving_speed, 0.1, "it stands")
		assert_gt(b.heading.dot(SphereMath.tangent_dir(to, b.dir)), 0.97, "turned to the lights")
	_run(37.0)
	assert_true(watching.is_empty(), "all let go")
	for i: int in 4:
		assert_true(str(_crew.robots()[i]["mode"]) in ["go", "work"], "back at work")
	var cleaned: float = 0.0
	_run(120.0)
	for u: Dictionary in _crew.robots():
		cleaned += float(u["log"]["cells"])
		assert_eq(float(u["log"]["unstuck"]), 0.0, "never stuck")
	assert_gt(cleaned, 0.0)
	assert_eq(_crew._claimed.size(), _claims().size(), "no claim without a robot")


func test_a_robot_goes_on_with_the_very_job_it_had() -> void:
	var u: Dictionary = _crew.spawn("scoopie", 0, 100)
	_run(3.0)
	var job: int = int(u["job"])
	var mode: String = str(u["mode"])
	assert_gt(job, -1)
	_p.call("start")
	_p.call("_hold", _crew, u)
	assert_eq(int(u["job"]), -1)
	_p.call("_release_all")
	assert_eq(int(u["job"]), job)
	assert_eq(str(u["mode"]), mode)
	assert_true(_crew.is_claimed(job))


func test_an_order_comes_first() -> void:
	var u: Dictionary = _crew.spawn("scoopie", 0, 100)
	_run(3.0)
	_p.call("start")
	_p.call("_hold", _crew, u)
	var old: int = int(_p.get("watching")[int(u["slot"])]["job"])
	var other: int = -1
	for c: int in _grid.cells_around(100, 2):
		if c != old and _cells.is_dirty(c) and not _crew.is_claimed(c):
			other = c
			break
	_crew.order(u, other)
	assert_eq(int(u["job"]), other, "it takes the order")
	_run(0.3)
	assert_true((_p.get("watching") as Dictionary).is_empty())
	assert_eq(int(u["job"]), other)
	assert_false(_crew.is_claimed(old), "and lets go of the old one")


func test_lumi_flying_off_or_a_freed_planet_leaves_no_robot_waiting() -> void:
	var u: Dictionary = _crew.spawn("scoopie", 0, 100)
	_run(3.0)
	_p.call("start")
	_run(12.0)
	assert_eq((_p.get("watching") as Dictionary).size(), 1)
	_w.patch.global_position = _crew.surface.ground(-_grid.centers[100])
	_run(1.0)
	assert_true((_p.get("watching") as Dictionary).is_empty(), "far off: let go, also without a body")
	assert_null(u["bot"])
	_w.patch.global_position = _crew.surface.ground(_crew.unit_dir(u))
	_run(2.0)
	_p.call("_hold", _crew, u)
	assert_eq((_p.get("watching") as Dictionary).size(), 1)
	_p.free()
	assert_ne(str(u["idle"]), "lights")
	assert_lte(float(u["rescan"]), 0.0, "it looks for work at once")


func test_a_save_in_the_middle_knows_nothing_of_it() -> void:
	_crew.spawn("scoopie", 0, 100)
	_run(3.0)
	_p.call("start")
	_run(12.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_crew.to_dict()))
	_p.call("stop")
	_crew.from_dict(saved)
	_run(8.0)
	assert_true(str(_crew.robots()[0]["mode"]) in ["go", "work"], "straight to work after a load")

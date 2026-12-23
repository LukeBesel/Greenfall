extends GutTest
## Rime's falling trash (planet/planets/rime/fun/sky_ice.gd): it comes down only on open clean ground
## away from everybody, waits, opens with three presses of E, and what was inside stays for good.

const SkyIce := preload("res://planet/planets/rime/fun/sky_ice.gd")
const Finds := preload("res://planet/planets/rime/fun/sky_finds.gd")
const FLAG := "rime_fun_sky_ice"


class Land extends Node3D:
	var line: bool = false
	var things: Array = []
	func is_settled() -> bool:
		return true
	func line_near(_d: Vector3, _r: float) -> bool:
		return line
	func entries_near(_d: Vector3, _r: float) -> Array:
		return things


class World extends Node3D:
	var patch: Node3D
	var interactables: Interactables


var _grid: SphereGrid
var _terrain: SphereTerrain
var _cells: SphereCells
var _land: Land
var _w: World
var _p: Node3D


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)
	_terrain = SphereTerrain.new(_grid, 7)


func before_each() -> void:
	GameState.flags.erase(FLAG)
	JunkCube.planet_radius = _terrain.R
	_cells = SphereCells.new(_grid.cell_count())
	_cells.junk.fill(0.0)
	_cells.state.fill(1)
	_cells.refresh_all()
	_land = Land.new()
	add_child_autofree(_land)
	_w = World.new()
	add_child_autofree(_w)
	_w.interactables = Interactables.new()
	_w.add_child(_w.interactables)
	_w.patch = Node3D.new()
	_w.add_child(_w.patch)
	_w.patch.global_position = _terrain.ground(_grid.centers[100])
	_p = _piece({})


func after_each() -> void:
	JunkCube.planet_radius = 0.0
	GameState.flags.erase(FLAG)


func _piece(state: Dictionary) -> Node3D:
	var p: Node3D = SkyIce.new()
	p.call("setup", "sky_ice", {"hubs": [Vector3.UP], "grid": _grid, "terrain": _terrain, "cells": _cells}, _land)
	_w.add_child(p)
	p.set_process(false)
	p.call("open_in", _w, state)
	return p


func _run(p: Node3D, seconds: float) -> void:
	for k: int in int(seconds / 0.1):
		p.call("_live", 0.1)
		if k % 3 == 0:
			p.call("_tend")


func _go(m: float) -> void:
	_w.patch.global_position = _terrain.ground(_grid.centers[100].rotated(SphereMath.any_perpendicular(_grid.centers[100]), m / _terrain.R))


func _place(p: Node3D, i: int) -> Vector3:
	return _terrain.ground(p.call("_dir", i))


func test_it_falls_a_little_way_off_and_waits() -> void:
	watch_signals(_p)
	assert_true(_p.call("can_start"))
	assert_false(GameState.flags.has(FLAG), "nothing is remembered before one falls")
	assert_true(_p.call("start"))
	var list: Array = _p.get("state")["list"]
	assert_eq(list.size(), 1)
	assert_eq((GameState.flags[FLAG]["list"] as Array).size(), 1, "saved from the moment it starts to fall")
	assert_false(_p.call("can_start"), "one at a time")
	var m: float = _place(_p, 0).distance_to(_w.patch.global_position)
	assert_between(m, 38.0, 92.0)
	_run(_p, 15.0)
	assert_signal_emit_count(_p, "ended", 1)
	assert_true(_p.get("standing").has(0), "it lies there")
	assert_false(bool(list[0]["open"]))
	_run(_p, 6.0)
	assert_true((_p.get("falling") as Dictionary).is_empty(), "the streak is gone")
	assert_signal_emit_count(_p, "ended", 1)
	assert_false(_p.call("can_start"), "none beside one that waits")


func test_it_wants_open_clean_dry_ground() -> void:
	_land.line = true
	assert_false(_p.call("start"), "not on the trail")
	_land.line = false
	_cells.state.fill(5)
	assert_false(_p.call("start"), "not on water")
	_cells.state.fill(0)
	_cells.junk.fill(1.0)
	_cells.refresh_all()
	assert_false(_p.call("start"), "not on trash")
	_cells.junk.fill(0.0)
	_cells.state.fill(1)
	_cells.refresh_all()
	assert_true((_p.get("state")["list"] as Array).is_empty())
	var at: Vector3 = _terrain.ground(_w.patch.global_position.normalized().rotated(Vector3.RIGHT, 50.0 / _terrain.R))
	assert_true(_p.call("_free", at))
	var c: int = _p.get("grid").cell_at(at.normalized())
	_cells.set_flag(c, SphereCells.F_SITE)
	assert_true(_p.call("_free", at), "a base's own clean ground will do")
	_cells.set_flag(c, SphereCells.F_HUB)
	assert_false(_p.call("_free", at), "not where its buildings stand")
	_cells.flags[c] = 0
	var walls := YardKeepOut.for_ground({"transform": Transform3D(Basis(), at)}, _terrain)
	_p.set("keep_out", walls)
	assert_true(_p.call("_free", at))
	walls.add_clear_box(Transform3D(Basis(), at + Vector3(2.0, 0, 0)), Vector2(3.0, 3.0))
	assert_false(_p.call("_free", at), "not in a building")
	_p.set("keep_out", null)
	_land.things = [[0, Transform3D(Basis(), at), 0]]
	assert_false(_p.call("_free", at), "not on a spire")


func test_it_lands_beside_whoever_walks_under_it() -> void:
	assert_true(_p.call("start"))
	var before: Vector3 = _place(_p, 0)
	_run(_p, 5.0)
	_w.patch.global_position = before
	_run(_p, 11.0)
	assert_gt(_place(_p, 0).distance_to(before), 11.0, "it came down somewhere else")
	assert_gt(_place(_p, 0).distance_to(_w.patch.global_position), 11.0)
	assert_true(_p.get("standing").has(0))


func test_three_presses_open_it_and_the_find_stays_after_a_load() -> void:
	_p.call("start")
	_run(_p, 22.0)
	var kind: String = _p.get("state")["list"][0]["k"]
	assert_false(_w.interactables.try_use(_w.patch.global_position), "too far to touch")
	_w.patch.global_position = _place(_p, 0) + _place(_p, 0).normalized().cross(Vector3.RIGHT).normalized() * 3.0
	_p.call("_tend")
	assert_string_contains(_w.interactables.prompt(_w.patch.global_position), "Crack the ice")
	assert_true(_w.interactables.try_use(_w.patch.global_position))
	assert_eq(int(_p.get("state")["list"][0]["hits"]), 1)
	_w.interactables.try_use(_w.patch.global_position)
	assert_false(bool(_p.get("state")["list"][0]["open"]))
	_w.interactables.try_use(_w.patch.global_position)
	assert_true(bool(_p.get("state")["list"][0]["open"]))
	assert_false(_w.interactables.try_use(_w.patch.global_position), "nothing more to press")
	_run(_p, 12.0)
	assert_true((_p.get("_opening") as Dictionary).is_empty())
	assert_almost_eq((_p.get("standing")[0].get_node("Find") as Node3D).rotation.length(), 0.0, 0.001, "on its feet")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags[FLAG]))
	_p.free()
	_p = _piece(saved)
	_p.call("_tend")
	assert_true(_p.get("standing").has(0), "still there after a load")
	assert_eq(str(_p.get("state")["list"][0]["k"]), kind)
	assert_eq(_w.interactables.count(), 0)
	assert_false((_p.call("left") as Array).has(kind), "each thing falls once")


func test_a_quit_on_the_way_down_finds_it_landed() -> void:
	_p.call("start")
	_run(_p, 4.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags[FLAG]))
	_p.free()
	_p = _piece(saved)
	_w.patch.global_position = _place(_p, 0) + _place(_p, 0).normalized().cross(Vector3.RIGHT).normalized() * 3.0
	_p.call("_tend")
	assert_true(_p.get("standing").has(0))
	assert_true(_w.interactables.try_use(_w.patch.global_position), "and it can be cracked")


func test_a_struck_block_keeps_its_cracks() -> void:
	_p.call("start")
	_p.call("stop")
	_p.get("state")["list"][0]["hits"] = 2.0
	_w.patch.global_position = _place(_p, 0) + _place(_p, 0).normalized().cross(Vector3.RIGHT).normalized() * 3.0
	_p.call("_tend")
	assert_true(_w.interactables.try_use(_w.patch.global_position))
	assert_true(bool(_p.get("state")["list"][0]["open"]), "the third press opens it")


func test_far_away_nothing_stands() -> void:
	_p.call("start")
	_run(_p, 22.0)
	assert_eq(_w.interactables.count(), 1)
	var kids: int = _p.get_child_count()
	assert_gt(kids, 0)
	_go(400.0)
	_p.call("_tend")
	await wait_process_frames(2)
	assert_eq(_p.get_child_count(), 0, "all taken down")
	assert_eq(_w.interactables.count(), 0)


func test_leaving_while_it_opens_leaves_it_open() -> void:
	_p.call("start")
	_run(_p, 22.0)
	for k: int in 3:
		_p.call("_strike", 0)
	_run(_p, 0.5)
	_go(400.0)
	_p.call("_tend")
	_run(_p, 1.0)
	assert_true((_p.get("_opening") as Dictionary).is_empty())
	assert_true(bool(_p.get("state")["list"][0]["open"]))


func test_twelve_things_then_no_more() -> void:
	assert_eq(Finds.KINDS.size(), Finds.LINES.size())
	for kind: String in Finds.KINDS:
		assert_true(Finds.LINES.has(kind))
		assert_lt(str(Finds.LINES[kind]).length(), 90)
		var n: Node3D = Finds.build(kind)
		assert_gt(n.find_children("*", "CollisionShape3D", true, false).size(), 0, kind + " is solid")
		n.free()
		_p.get("state")["list"].append({"k": kind, "p": [0.0, 0.0, 1.0], "yaw": 0.0, "hits": 3, "open": true})
	assert_false(_p.call("can_start"))
	assert_false(_p.call("start"))


func test_robots_steer_round_it() -> void:
	var surface := SphereSurface.new(_grid.radius_m)
	surface.height_fn = _terrain.height
	surface.cell_fn = func(q: Vector3, _h: int) -> int: return _grid.cell_at(q)
	surface.center_fn = func(c: int) -> Vector3: return _grid.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_grid, _cells, null, surface, SphereSwarm.new(surface))
	_p.call("start")
	assert_eq((crew._site_obs["rime_sky_ice"] as Array).size(), 1)
	_p.free()
	assert_false(crew._site_obs.has("rime_sky_ice"), "and nothing is left behind")

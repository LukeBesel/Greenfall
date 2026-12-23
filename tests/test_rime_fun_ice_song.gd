extends GutTest
## Rime's singing ice (planet/planets/rime/fun/ice_song.gd): plates that ring under Lumi, icicles that fall
## beside him and never on him, both away from the bases and the two lakes, and nothing left behind.

const Outskirts := preload("res://planet/planets/rime/rime_outskirts.gd")
const IceSong := preload("res://planet/planets/rime/fun/ice_song.gd")
const Base := preload("res://tests/test_rime_fun_geysers.gd")

static var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var hubs: Array[Vector3] = []
var stand: Base.Stand
var land: Node3D
var ice: Node3D
var lumi: Patch


func before_all() -> void:
	if grid == null:
		grid = SphereGrid.for_freq(64)


func before_each() -> void:
	terrain = SphereTerrain.new(grid, 4471)
	cells = SphereCells.new(grid.cell_count())
	var a: float = 1500.0 / terrain.R
	hubs = [Vector3.UP, Vector3.UP.rotated(Vector3.RIGHT, a), Vector3.UP.rotated(Vector3.FORWARD, a), Vector3.UP.rotated(Vector3.RIGHT, -a)]
	stand = Base.Stand.new()
	add_child_autofree(stand)
	stand.interactables = Interactables.new()
	stand.add_child(stand.interactables)
	stand.objectives = Base.Card.new()
	stand.add_child(stand.objectives)
	stand.objectives.chain.clear()
	var surf := SphereSurface.new(terrain.R)
	surf.height_fn = terrain.height
	lumi = Patch.new()
	lumi.input = FeelProbe.FeelInput.new()
	lumi.enable_sphere(surf, null)
	stand.add_child(lumi)
	stand.patch = lumi
	lumi.set_physics_process(false)  # the test puts him where he should be
	lumi.place_on_sphere(Vector3.UP * terrain.R, Vector3.RIGHT)
	var ctx: Dictionary = {"planet": "rime", "grid": grid, "terrain": terrain, "cells": cells, "hubs": hubs, "seed": 77, "keep_out": null, "focus": lumi}
	land = Outskirts.build(stand, ctx)
	land.call("_plan_all")
	ice = IceSong.new()
	ice.call("setup", "ice_song", ctx, land)
	stand.add_child(ice)
	ice.set_process(false)
	ice.call("open_in", stand)
	ice.call("place_all")


func _go(at: Vector3, way: Vector3 = Vector3.RIGHT) -> void:
	lumi.place_on_sphere(terrain.ground(at), way)
	ice.call("_tend")


func _rings() -> int:
	var n: int = 0
	for v: Vector4 in ice.get("_marks"):
		n += 1 if v.w >= 0.0 else 0
	return n


func test_the_plates_lie_on_the_trail_away_from_bases_and_the_two_lakes() -> void:
	var rows: Array = ice.get("rows")
	assert_gt(rows.size(), 4)
	for row: Dictionary in rows:
		assert_between((row["plates"] as Array).size(), 5, 9)
		for p: Array in row["plates"]:
			var at: Vector3 = (p[0] as Transform3D).origin
			assert_almost_eq(terrain.altitude(at), 0.045, 0.03, "flat on the ground")
			for i: int in hubs.size():
				assert_gt(hubs[i].angle_to(at) * terrain.R, 379.0 if i == 3 else 130.0, "base %d" % i)
			assert_between(int(p[2]), 0, IceSong.NOTES.size() - 1)


func test_each_plate_rings_once_under_his_foot_and_again_when_he_walks_on() -> void:
	var row: Dictionary = ice.get("rows")[0]
	var plates: Array = row["plates"]
	var first: Vector3 = (plates[0][0] as Transform3D).origin
	var second: Vector3 = (plates[1][0] as Transform3D).origin
	_go(first + (first - second) * 1.2)
	ice.call("_live", 0.016)
	assert_eq(_rings(), 0, "beside the ice it is quiet")
	_go(first)
	ice.call("_live", 0.016)
	assert_eq(_rings(), 1)
	for k: int in 20:
		ice.call("_live", 0.016)
	assert_eq(_rings(), 1, "standing still it does not go on")
	_go(second)
	ice.call("_live", 0.016)
	assert_eq(_rings(), 2, "the next plate")
	for k: int in 120:
		ice.call("_live", 0.02)
	assert_eq(_rings(), 0, "and the light fades")


func test_the_notes_are_one_scale_and_small_plates_are_high() -> void:
	for row: Dictionary in ice.get("rows"):
		for p: Array in row["plates"]:
			for q: Array in row["plates"]:
				if int(p[2]) > int(q[2]):
					assert_lt(float(p[1]), float(q[1]))
	for n: int in IceSong.NOTES:
		assert_has([0, 2, 5, 7, 9], posmod(n, 12), "D E G A B")


func _frame_near() -> Array:
	for row: Dictionary in ice.get("rows"):
		_go(row["mid"])
		ice.set("_seen_from", Vector3.INF)
		ice.call("_tend")
		for key: Vector3i in ice.get("_frames"):
			if (ice.get("_frames")[key]["ice"] as Array).size() >= 7:
				return [key, ice.get("_frames")[key]]
	return []


func test_icicles_fall_beside_him_never_on_him_and_grow_back() -> void:
	var nearest: float = INF
	var fell: int = 0
	for turn: int in 12:
		var got: Array = _frame_near()
		assert_false(got.is_empty(), "some trestle has icicles")
		var f: Dictionary = got[1]
		var xf: Transform3D = f["at"]
		var z: Vector3 = xf.basis.z.normalized()
		var x: Vector3 = xf.basis.x.normalized()
		var p: Vector3 = terrain.ground(xf.origin) - z * 2.4 + x * (0.25 * (turn % 5) - 0.5)
		f["armed"] = true
		lumi.place_on_sphere(p, z)
		for k: int in 150:
			p += z * (4.6 / 60.0) * (1.0 if turn % 3 != 2 or k < 25 else -1.0)  # and he may turn round
			lumi.global_position = terrain.ground(p)
			lumi.sphere_motor.hv = z * 4.6 * (1.0 if turn % 3 != 2 or k < 25 else -1.0)
			ice.call("_live", 1.0 / 60.0)
			for d: Dictionary in ice.get("_falls"):
				fell += 1
				if float(d["v"]) > 0.0:
					var off: Vector3 = (d["xf"] as Transform3D).origin - lumi.global_position
					var u: Vector3 = lumi.global_position.normalized()
					nearest = minf(nearest, (off - u * off.dot(u)).length())
		lumi.sphere_motor.hv = Vector3.ZERO
		for k: int in 120:
			ice.call("_live", 1.0 / 60.0)
		assert_eq((ice.get("_falls") as Array).size(), 0, "all have come down")
		var left: int = 0
		for one: Array in f["ice"]:
			left += 1 if one[2] else 0
		assert_gt(left, 1, "a trestle is never bare")
	assert_gt(fell, 0, "some fell")
	assert_gt(nearest, 1.0, "never on him: %.2f m" % nearest)
	assert_gt((ice.get("_down") as Dictionary).size(), 0, "what fell is gone")
	var key: Vector3i = (ice.get("_down") as Dictionary).keys()[0]
	_go(hubs[0] * terrain.R)
	ice.set("_seen_from", Vector3.INF)
	ice.call("_tend")
	for k: int in (ice.get("_down")[key] as Dictionary).keys():
		ice.get("_down")[key][k] = Time.get_ticks_msec() - IceSong.REGROW_MS - 1
	_go(Vector3(key))
	ice.set("_seen_from", Vector3.INF)
	ice.call("_tend")
	assert_false((ice.get("_down") as Dictionary).has(key), "after some time away they have grown again")


func test_far_away_nothing_stands_and_nothing_is_saved() -> void:
	while not bool(land.get("_meshes_done")):  # the land's own scratch nodes are gone then
		await get_tree().process_frame
	var loose: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_frame_near()
	assert_not_null(ice.get("_plates"))
	assert_not_null(ice.get("_icicles"))
	_go(hubs[0] * terrain.R)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_null(ice.get("_plates"))
	assert_null(ice.get("_icicles"))
	assert_false(GameState.flags.has("rime_fun_ice_song"))
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), loose, "no loose nodes")

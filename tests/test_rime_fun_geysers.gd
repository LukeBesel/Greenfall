extends GutTest
## Rime's warm vents (planet/planets/rime/fun/geysers.gd): where they may lie, the lift and where it sets
## Lumi down, what leaves him alone, the poor vent, the things they blow up, and nothing left behind.

const Outskirts := preload("res://planet/planets/rime/rime_outskirts.gd")
const Vents := preload("res://planet/planets/rime/fun/geysers.gd")


class Stand extends Node3D:
	var patch: Node3D
	var objectives: Objectives
	var interactables: Interactables


class Card extends Objectives:
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass


static var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var hubs: Array[Vector3] = []
var stand: Stand
var land: Node3D
var keep: YardKeepOut
var vents: Node3D
var lumi: Patch
var inp: FeelProbe.FeelInput


func before_all() -> void:
	if grid == null:
		grid = SphereGrid.for_freq(64)


func before_each() -> void:
	terrain = SphereTerrain.new(grid, 4471)
	cells = SphereCells.new(grid.cell_count())
	var a: float = 1500.0 / terrain.R
	hubs = [Vector3.UP, Vector3.UP.rotated(Vector3.RIGHT, a), Vector3.UP.rotated(Vector3.FORWARD, a)]
	stand = Stand.new()
	add_child_autofree(stand)
	stand.interactables = Interactables.new()
	stand.add_child(stand.interactables)
	stand.objectives = Card.new()
	stand.add_child(stand.objectives)
	stand.objectives.chain.clear()
	var surf := SphereSurface.new(terrain.R)
	surf.height_fn = terrain.height
	lumi = Patch.new()
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	lumi.input = inp
	lumi.enable_sphere(surf, null)
	stand.add_child(lumi)
	stand.patch = lumi
	lumi.place_on_sphere(Vector3.UP * terrain.R, Vector3.RIGHT)
	keep = YardKeepOut.new()
	keep.radius = terrain.R
	var ctx: Dictionary = {"planet": "rime", "grid": grid, "terrain": terrain, "cells": cells, "hubs": hubs, "seed": 77, "keep_out": keep, "focus": lumi}
	land = Outskirts.build(stand, ctx)
	land.call("_plan_all")
	vents = _piece(ctx)


func _piece(ctx: Dictionary) -> Node3D:
	var p: Node3D = Vents.new()
	p.call("setup", "geysers", ctx, land)
	stand.add_child(p)
	p.set_process(false)
	p.call("open_in", stand)
	p.call("place_all")
	return p


func _list() -> Array:
	return vents.get("vents")


## Lumi `before` metres short of vent i, heading for it; the vents near him stand.
func _before(i: int, before: float) -> Vector3:
	var at: Vector3 = terrain.ground(_list()[i]["dir"])
	var way: Vector3 = SphereMath.any_perpendicular(at.normalized())
	for other: int in [i + 1, i - 1]:  # along its row
		if other >= 0 and other < _list().size() and _list()[other]["row"] == _list()[i]["row"]:
			way = (terrain.ground(_list()[other]["dir"]) - at).normalized()
			break
	lumi.place_on_sphere(at - way * before, way)
	for k: int in 8:
		vents.call("_tend")
	return way


func _good() -> int:
	for i: int in _list().size():
		if not _list()[i]["poor"]:
			return i
	return -1


func _until(done: Callable, ticks: int) -> bool:
	for k: int in ticks:
		if done.call():
			return true
		await get_tree().physics_frame
	return done.call()


func _riding() -> bool:
	return not (vents.get("ride") as Dictionary).is_empty()


func test_they_lie_in_rows_away_from_bases_water_and_the_trail() -> void:
	assert_gt(_list().size(), 5, "a few rows")
	var rows: Dictionary = {}
	for v: Dictionary in _list():
		var dir: Vector3 = v["dir"]
		rows[v["row"]] = int(rows.get(v["row"], 0)) + 1
		for h: Vector3 in hubs:
			assert_gt(h.angle_to(dir) * terrain.R, 169.0, "outside every base")
		assert_false(bool(land.call("is_track_cell", grid.cell_at(dir))) and bool(keep.in_building(dir)), "nothing is built there")
		assert_true(keep.blocks(dir), "no trash is laid on it")
		assert_false(keep.in_building(dir), "but it is no building")
		assert_between(float(v["up"]), 4.0, 7.0)
	for n: int in rows.values():
		assert_between(n, 2, 4)


func test_the_same_planet_has_the_same_vents_and_water_has_none() -> void:
	var first: Array = _list().map(func(v: Dictionary) -> Vector3: return v["dir"])
	for c: int in grid.cell_count():
		cells.state[c] = 5 if grid.centers[c].z > 0.0 else cells.state[c]
	var ctx: Dictionary = {"grid": grid, "terrain": terrain, "cells": cells, "hubs": hubs, "keep_out": null}
	var wet: Node3D = _piece(ctx)
	for v: Dictionary in wet.get("vents"):
		assert_ne(int(cells.state[grid.cell_at(v["dir"])]), 5, "none in water")
	cells.state.fill(0)
	var again: Node3D = _piece(ctx)
	assert_eq(again.get("vents").map(func(v: Dictionary) -> Vector3: return v["dir"]), first)


func test_a_step_lifts_him_and_sets_him_down_ahead() -> void:
	var i: int = _good()
	var way: Vector3 = _before(i, 2.4)
	var at: Vector3 = terrain.ground(_list()[i]["dir"])
	inp.stick = way
	assert_true(await _until(_riding, 400), "walking onto it lifts him")
	inp.stick = Vector3.ZERO
	var peak: Array = [0.0]
	var hard: Array = [0.0]
	lumi.sphere_motor.landed.connect(func(v: float) -> void: hard[0] = maxf(hard[0], v))
	var down := func() -> bool:
		peak[0] = maxf(peak[0], terrain.altitude(lumi.global_position))
		return not _riding()
	assert_true(await _until(down, 900), "it ends")
	assert_almost_eq(float(peak[0]), float(_list()[i]["up"]), 0.5, "as high as this vent lifts")
	assert_true(lumi.sphere_motor.grounded, "he stands")
	assert_lt(float(hard[0]), 2.5, "set down gently")
	var gone: Vector3 = lumi.global_position - at
	assert_between(gone.length(), 4.0, 12.5, "a few metres on")
	assert_gt(gone.normalized().dot(way), 0.7, "the way he was going")
	for k: int in 60:
		await get_tree().physics_frame
	assert_lt(terrain.altitude(lumi.global_position), 0.3)
	assert_false(_riding(), "and is not caught again")


func test_a_row_is_a_way_to_travel() -> void:
	var i: int = -1
	for k: int in _list().size() - 1:
		if _list()[k]["row"] == _list()[k + 1]["row"] and not _list()[k]["poor"] and not _list()[k + 1]["poor"]:
			i = k
			break
	assert_gt(i, -1)
	var way: Vector3 = _before(i, 2.0)
	var used: Dictionary = {}
	inp.stick = way
	await _until(func() -> bool:
		if _riding():
			used[int(vents.get("ride")["vent"])] = true
		return used.size() >= 2, 1600)
	inp.stick = Vector3.ZERO
	assert_true(used.has(i) and used.has(i + 1), "holding one way takes him from one to the next: %s" % str(used.keys()))


func test_a_heap_is_flown_over_but_never_landed_on() -> void:
	var i: int = _good()
	var way: Vector3 = _before(i, 0.3)
	var at: Vector3 = terrain.ground(_list()[i]["dir"])
	var heap := StaticBody3D.new()
	heap.collision_layer = PhysLayers.MOUND
	var cs := CollisionShape3D.new()
	cs.shape = SphereShape3D.new()
	(cs.shape as SphereShape3D).radius = 2.2
	heap.add_child(cs)
	stand.add_child(heap)
	heap.global_position = at + way * 10.5
	await get_tree().physics_frame
	assert_true(await _until(_riding, 200))
	assert_true(await _until(func() -> bool: return not _riding(), 900))
	assert_lt(terrain.altitude(lumi.global_position), 0.5, "on the ground")
	assert_gt(lumi.global_position.distance_to(heap.global_position), 2.6, "not on the heap")


func test_with_something_solid_all_round_he_goes_straight_up_and_down() -> void:
	var i: int = _good()
	var way: Vector3 = _before(i, 0.3)
	var at: Vector3 = terrain.ground(_list()[i]["dir"])
	var u: Vector3 = at.normalized()
	for k: int in 10:
		var body := StaticBody3D.new()
		body.collision_layer = PhysLayers.PROP
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		(cs.shape as BoxShape3D).size = Vector3(4.6, 4.6, 4.6)
		body.add_child(cs)
		stand.add_child(body)
		body.global_position = at + way.rotated(u, k * TAU / 10.0) * 6.5
	await get_tree().physics_frame
	assert_true(await _until(_riding, 200))
	assert_almost_eq(float(vents.get("ride")["far"]), 0.0, 0.01, "nowhere to go")
	assert_true(await _until(func() -> bool: return not _riding(), 900))
	assert_lt(lumi.global_position.distance_to(at), 1.6, "he comes down where he was")
	for k: int in 120:
		await get_tree().physics_frame
	assert_false(_riding(), "and it waits till he has stepped off")


func test_it_leaves_the_boost_the_films_and_the_sled_alone() -> void:
	var i: int = _good()
	var way: Vector3 = _before(i, 0.2)
	lumi.cine_hold = true
	assert_false(await _until(_riding, 60), "not in a film")
	lumi.cine_hold = false
	lumi.sphere_motor.speed_mult = 2.0
	assert_false(await _until(_riding, 60), "not on the sled")
	lumi.sphere_motor.speed_mult = 1.0
	lumi.place_on_sphere(terrain.ground(_list()[i]["dir"]) - way * 6.0, way)
	lumi.sphere_motor.hv = way * 16.0
	inp.stick = way
	inp.boost = true
	lumi.sphere_motor.boost_t = 1.0
	var lifted: bool = await _until(_riding, 60)
	inp.boost = false
	inp.stick = Vector3.ZERO
	assert_false(lifted, "a boost runs over it")
	assert_gt(lumi.global_position.distance_to(terrain.ground(_list()[i]["dir"])), 2.0)


func test_a_film_in_mid_flight_lets_go_of_him() -> void:
	_before(_good(), 0.2)
	assert_true(await _until(_riding, 200))
	for k: int in 40:
		await get_tree().physics_frame
	lumi.cine_hold = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_false(_riding())
	lumi.cine_hold = false


func test_the_poor_one_only_says_pfff_until_it_has_had_enough() -> void:
	var i: int = _good()
	_list()[i]["poor"] = true
	_before(i, 0.2)
	for k: int in 3:
		vents.call("step_on", i)
		assert_false(_riding(), "pfff")
	vents.call("step_on", i)
	assert_true(_riding(), "it had been saving up")


func test_what_it_blows_up_lies_there_and_the_scoop_takes_it() -> void:
	var i: int = _good()
	_before(i, 5.0)
	await get_tree().physics_frame
	for kind: String in ["boot", "duck", "kettle"]:
		assert_true(bool(vents.call("throw_toy", i, kind)), kind)
	assert_true(vents.is_in_group("local_salvage"))
	var toys: Dictionary = vents.get("toys")
	for k: int in 300:
		vents.call("_live", 1.0 / 60.0)
	for n: int in toys:
		assert_true(toys[n]["rest"], "%s lies still" % toys[n]["kind"])
		var p: Vector3 = (toys[n]["node"] as Node3D).global_position
		assert_almost_eq(terrain.altitude(p), 0.0, 0.2)
		assert_gt(p.distance_to(terrain.ground(_list()[i]["dir"])), 1.5, "beside the vent")
	var n0: int = toys.keys()[0]
	var at: Vector3 = (toys[n0]["node"] as Node3D).global_position
	var mouth: Vector3 = at + SphereMath.any_perpendicular(at.normalized()) * 1.0
	var got: Dictionary = vents.call("take_near", mouth, (at - mouth).normalized(), 2.4, 1.4)
	assert_true(Economy.junk_types.has(got["type"]) and got["mesh"] is Mesh and float(got["volume"]) < 1.0)
	assert_eq(toys.size(), 2)
	for n: int in toys.keys():
		vents.call("_drop_toy", n)
	assert_false(vents.is_in_group("local_salvage"))


func test_far_away_nothing_stands_and_nothing_is_saved() -> void:
	var i: int = _good()
	while not bool(land.get("_meshes_done")):  # the land's own scratch nodes are gone then
		await get_tree().process_frame
	var loose: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_before(i, 5.0)
	await get_tree().physics_frame
	vents.call("throw_toy", i, "duck")
	assert_gt((vents.get("_near") as Dictionary).size(), 0)
	lumi.place_on_sphere(hubs[0] * terrain.R, Vector3.RIGHT)
	for k: int in 4:
		vents.call("_tend")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq((vents.get("_near") as Dictionary).size(), 0)
	assert_eq(vents.get_child_count(), 0, "no node is left")
	assert_false(GameState.flags.has("rime_fun_geysers"))
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), loose, "no loose nodes")

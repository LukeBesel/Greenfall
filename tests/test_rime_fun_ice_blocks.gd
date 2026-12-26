extends GutTest
## Rime's frozen moments (planet/planets/rime/fun/ice_blocks.gd): where they stand, melting one by leaning
## on it, walking off and going on, what a save keeps, and that nothing is left behind.

const Blocks := preload("res://planet/planets/rime/fun/ice_blocks.gd")
const Outskirts := preload("res://planet/planets/rime/rime_outskirts.gd")


class World extends Node3D:
	var patch: Node3D
	var interactables: Interactables


class Lumi extends Node3D:
	var model: Node3D
	var sphere_motor: SphereMotor


static var _grid: SphereGrid
static var _terrain: SphereTerrain
static var _hubs: Array[Vector3] = []
var _world: World
var _land: Node3D
var _piece: Node3D


func before_all() -> void:
	_grid = SphereGrid.for_freq(205)
	_terrain = SphereTerrain.new(_grid, 4471)
	_hubs.clear()
	for i: int in 16:  # sixteen bases spread evenly over the globe, a kilometre and more apart
		var y: float = 1.0 - (i + 0.5) / 8.0
		var a: float = i * 2.399963
		_hubs.append(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)))


func before_each() -> void:
	GameState.flags.erase("rime_fun_ice_blocks")
	_world = World.new()
	add_child(_world)
	_world.interactables = Interactables.new()
	_world.add_child(_world.interactables)
	var me := Lumi.new()
	me.model = Node3D.new()
	me.add_child(me.model)
	_world.patch = me
	_world.add_child(me)
	me.global_position = _hubs[0] * _terrain.R


func after_each() -> void:
	GameState.flags.erase("rime_fun_ice_blocks")
	GameState.flags.erase("rime_hall")
	GameState.flags.erase("rime_tracks")
	_world.free()
	_world = null


func _open(p_state: Dictionary = {}, bare: bool = false) -> void:
	var ctx: Dictionary = {"planet": "rime", "grid": _grid, "terrain": _terrain, "cells": SphereCells.new(_grid.cell_count()), "hubs": _hubs, "seed": 4471, "keep_out": null, "focus": _world.patch}
	if _land == null or not is_instance_valid(_land):
		_land = Outskirts.build(_world, ctx)
		_land.set_process(false)
		_land.call("_plan_all")
	_piece = Blocks.new()
	_piece.call("setup", "ice_blocks", ctx, _land)
	_world.add_child(_piece)
	_piece.set_process(false)
	_piece.call("open_in", _world, p_state)
	if bare:
		return
	_piece.set("land", Settled.new(_land))


## The real land, called settled at once (its meshes are not wanted here).
class Settled extends Node3D:
	var land: Node3D
	var cleared: Array[Vector3] = []
	var _edges: Array:
		get:
			return land.get("_edges")
	func _init(p_land: Node3D) -> void:
		land = p_land
		p_land.add_child(self)
	func is_settled() -> bool:
		return true
	func clear_disc(d: Vector3, r: float) -> void:
		cleared.append(d)
		land.call("clear_disc", d, r)
	func line_near(d: Vector3, r: float) -> bool:
		return land.call("line_near", d, r)
	func _dir(e: Dictionary, s: float, lat: float = 0.0) -> Vector3:
		return land.call("_dir", e, s, lat)


## Stands Lumi before the front of a block and lets it be put up.
func _go_to(what: String, off: float = 0.9) -> Node3D:
	var site: int = 0
	for p: Array in Blocks.PLACES:
		if p[0] == what:
			site = p[1]
	_world.patch.global_position = _hubs[site] * _terrain.R
	for k: int in 40:
		_piece.call("_tend")
		if (_piece.get("_spots") as Dictionary).has(what):
			break
	var spot: Variant = (_piece.get("_spots") as Dictionary).get(what)
	assert_true(spot is Transform3D, "%s has a place" % what)
	if not spot is Transform3D:
		return null
	_world.patch.global_position = (spot as Transform3D).origin
	for k: int in 6:
		_piece.call("_tend")
	var b: Node3D = (_piece.get("_blocks") as Dictionary).get(what)
	assert_not_null(b, "%s stands when he is near" % what)
	for k: int in 40:
		_piece.call("_live", 0.01)
	_world.patch.global_position = (spot as Transform3D) * Vector3(0.1, 0.3, float((b.get("half") as Vector3).z) + off)
	return b


func _run(seconds: float) -> void:
	for k: int in int(seconds / 0.05):
		_piece.call("_live", 0.05)


func _press() -> bool:
	return _world.interactables.try_use(_world.patch.global_position)


func _prompt() -> String:
	return _world.interactables.prompt(_world.patch.global_position)


func test_every_moment_has_a_free_place_near_its_base() -> void:
	_open()
	for p: Array in Blocks.PLACES:
		_world.patch.global_position = _hubs[int(p[1])] * _terrain.R
		for k: int in 4:
			_piece.call("_tend")
		var spot: Variant = (_piece.get("_spots") as Dictionary).get(p[0])
		assert_true(spot is Transform3D, "%s has a place at base %d" % p)
		if spot is Transform3D:
			var at: Vector3 = (spot as Transform3D).origin
			var m: float = INF
			for h: Vector3 in _hubs:
				m = minf(m, h.angle_to(at) * _terrain.R)
			assert_between(m, 60.0, 400.0, "%s stands %d m from a base" % [p[0], int(m)])
			assert_false(_land.call("line_near", at.normalized(), 3.0), "%s keeps off the trail" % p[0])
			assert_almost_eq((spot as Transform3D).basis.y.dot(at.normalized()), 1.0, 0.001, "upright")
	assert_eq(_piece.call("total"), Blocks.PLACES.size())
	assert_eq(_piece.call("found"), 0)
	assert_false(GameState.flags.has("rime_fun_ice_blocks"), "nobody met one: the save says nothing")


func test_the_places_are_the_same_every_time() -> void:
	_open()
	for k: int in 6:
		_piece.call("_tend")
	var first: Transform3D = _piece.get("_spots")["breakfast"]
	_piece.free()
	_open()
	for k: int in 6:
		_piece.call("_tend")
	assert_true(first.is_equal_approx(_piece.get("_spots")["breakfast"]))


func test_every_moment_moves_and_comes_to_rest() -> void:
	var makers: Dictionary = preload("res://planet/planets/rime/fun/ice_moments_table.gd").all()
	makers.merge(preload("res://planet/planets/rime/fun/ice_moments_yard.gd").all())
	for p: Array in Blocks.PLACES:
		var m: Node3D = (makers[p[0]] as GDScript).new()
		m.set("id", p[0])
		m.call("build")
		while bool(m.call("work")):
			pass
		add_child(m)
		var half: Vector3 = m.get("half")
		var ice := AABB(Vector3(-half.x, -0.3, -half.z), Vector3(half.x * 2.0, half.y * 2.0 + 0.3, half.z * 2.0)).grow(0.03)
		var length: float = m.get("length")
		m.call("pose", 0.0)
		var frozen: AABB = _bounds(m)
		assert_true(ice.encloses(frozen), "%s fits in its ice: %s in %s" % [p[0], frozen, ice])
		m.call("pose", length - 0.04)
		var late: Array = _places(m)
		m.call("pose", length)
		var last: Array = _places(m)
		m.call("pose", 0.0)
		var start: Array = _places(m)
		assert_ne(start, last, "%s goes on" % p[0])
		var drift: float = 0.0
		for i: int in last.size():
			drift = maxf(drift, (last[i] as Transform3D).origin.distance_to((late[i] as Transform3D).origin))
		assert_lt(drift, 0.02, "%s has come to rest" % p[0])
		m.call("pose", length)
		assert_gt(_bounds(m).position.y, -0.12, "%s: nothing fell through the snow" % p[0])
		for c: Array in m.get("cues"):
			assert_between(float(c[0]), 0.0, length, "%s: every sound comes" % p[0])
		m.free()


func _all(m: Node3D) -> Array:
	return m.find_children("*", "Node3D", true, false)


func _places(m: Node3D) -> Array:
	var out: Array = []
	for n: Node3D in _all(m):
		if n is MultiMeshInstance3D:
			out.append_array(m.get("now"))  # (a headless MultiMesh forgets them)
		else:
			out.append(n.global_transform)
	return out


func _bounds(m: Node3D) -> AABB:
	var box := AABB()
	for n: Node3D in _all(m):
		if n is MeshInstance3D and n.is_visible_in_tree():
			var mesh: Mesh = (n as MeshInstance3D).mesh
			for s: int in mesh.get_surface_count():
				for v: Vector3 in (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var p: Vector3 = n.global_transform * v
					box = AABB(p, Vector3.ZERO) if box.size == Vector3.ZERO and box.position == Vector3.ZERO else box.expand(p)
	return box


func test_leaning_melts_it_and_the_moment_finishes() -> void:
	_open()
	var b: Node3D = _go_to("breakfast")
	assert_eq(_prompt(), "E   lean on the ice")
	_run(3.0)
	assert_eq(float(b.get("melt")), 0.0, "nothing melts by itself")
	assert_true(_press())
	assert_eq(_prompt(), "", "nothing to press while he leans")
	_run(4.0)
	assert_between(float(b.get("melt")), 0.2, 0.8, "a few calm seconds")
	assert_ne((_world.patch as Lumi).model.position, Vector3.ZERO, "he leans in")
	_run(5.0)
	assert_true(b.get("open_"), "the ice is gone")
	assert_eq(_piece.call("found"), 1)
	assert_true(_piece.call("is_done", "breakfast"))
	assert_eq(GameState.flags["rime_fun_ice_blocks"]["done"], ["breakfast"], "saved at once")
	_run(6.0)
	assert_eq(float(b.get("time")), float(b.get("moment").get("length")), "the toast has landed")
	assert_eq((_world.patch as Lumi).model.position, Vector3.ZERO, "he stands straight again")
	assert_eq((_world.patch as Lumi).model.rotation, Vector3.ZERO)
	assert_eq(_prompt(), "", "nothing more to do here")


func test_walking_off_keeps_what_is_melted_and_a_save_too() -> void:
	_open()
	var b: Node3D = _go_to("breakfast")
	_press()
	_run(3.6)
	_world.patch.global_position += (b.global_basis.z) * 0.5
	_run(1.0)
	var melt: float = b.get("melt")
	assert_between(melt, 0.1, 0.9)
	_run(2.0)
	assert_eq(float(b.get("melt")), melt, "it waits for him")
	assert_eq((_world.patch as Lumi).model.position, Vector3.ZERO)
	assert_eq(_prompt(), "E   lean on it again")
	var saved: Variant = JSON.parse_string(JSON.stringify(GameState.flags["rime_fun_ice_blocks"]))
	_piece.free()
	_open(saved)
	b = _go_to("breakfast")
	assert_almost_eq(float(b.get("melt")), melt, 0.01, "loaded as it was left")
	_press()
	_run(8.0)
	assert_true(b.get("open_"))
	assert_false((GameState.flags["rime_fun_ice_blocks"]["melt"] as Dictionary).has("breakfast"))


func test_a_shove_is_not_walking_off() -> void:
	_open()
	var b: Node3D = _go_to("breakfast")
	var me := _world.patch as Lumi
	me.sphere_motor = SphereMotor.new()
	_press()
	_run(2.0)
	var out: float = me.model.position.length()
	for i: int in 2:  # a bale drops out behind him, twice
		me.global_position -= b.global_basis.z * 0.23
		_run(1.0)
	assert_eq(_piece.get("_at"), "breakfast", "he leans on")
	assert_lt(me.model.position.length(), out, "and does not sink into the ice")
	var melt: float = b.get("melt")
	me.sphere_motor.hv = b.global_basis.z * 2.0  # his own steps
	me.global_position += b.global_basis.z * 0.5
	_run(1.0)
	assert_eq(_piece.get("_at"), "", "now he has walked off")
	assert_almost_eq(float(b.get("melt")), melt, 0.02)
	me.sphere_motor.hv = Vector3.ZERO
	_press()
	_run(9.0)
	assert_true(b.get("open_"))


func test_a_melted_one_stays_as_it_ended() -> void:
	_open({"done": ["breakfast"]})
	var b: Node3D = _go_to("breakfast")
	assert_true(b.get("open_"))
	assert_eq(float(b.get("time")), float(b.get("moment").get("length")))
	assert_null(b.find_child("NearWalls", true, false), "no ice")
	assert_false(_press(), "nothing to press")
	assert_eq(_piece.call("found"), 1)


func test_a_far_lumi_takes_them_away_and_stops_leaning() -> void:
	_open()
	_go_to("breakfast")
	_press()
	_run(3.0)
	_world.patch.global_position = _hubs[9] * _terrain.R  # a rocket took him
	_run(1.0)
	_piece.call("_tend")
	_piece.call("_tend")
	await wait_physics_frames(2)
	assert_false((_piece.get("_blocks") as Dictionary).has("breakfast"))
	assert_null(_piece.find_child("Ice_breakfast", true, false))
	assert_eq(_piece.get("_at"), "")
	assert_eq((_world.patch as Lumi).model.position, Vector3.ZERO, "he does not go on leaning in the air")
	assert_gt(float(GameState.flags["rime_fun_ice_blocks"]["melt"]["breakfast"]), 0.0)


func test_it_makes_way_for_a_story_chapters_ice() -> void:
	_open()
	for k: int in 6:
		_piece.call("_tend")
	var before: Transform3D = _piece.get("_spots")["breakfast"]
	var d: Vector3 = before.origin.normalized()
	GameState.flags["rime_hall"] = {"ice": {"floor": [d.x, d.y, d.z, 20.0]}}
	_world.patch.global_position = before.origin
	for k: int in 8:
		_piece.call("_tend")
	var after: Transform3D = _piece.get("_spots")["breakfast"]
	assert_gt(after.origin.distance_to(before.origin), 20.0, "it stands somewhere else")


## The last tracks lays seven fields round base 3, up to 22 m wide from their middle, beside the same trail.
func test_a_standing_one_makes_way_for_a_field_of_the_last_tracks() -> void:
	_open()
	var before: Vector3 = _go_to("letterbox").global_position
	var d: Vector3 = before.normalized()
	GameState.flags["rime_tracks"] = {"ice": {"f2": [d.x, d.y, d.z, 21.0]}}
	for k: int in 8:
		_piece.call("_tend")
	for b: Node3D in (_piece.get("_blocks") as Dictionary).values():
		assert_gt(b.global_position.distance_to(before), 21.0, "no block of ice stands in the field")
	var after: Variant = (_piece.get("_spots") as Dictionary).get("letterbox")
	assert_true(after is Transform3D, "it has another place")
	if after is Transform3D:
		assert_gt((after as Transform3D).origin.distance_to(before), 21.0)


## Most scenes are smaller than the room _tend() asks for beside a chapter's ice. In the ring between the two a
## place was found and given up again for ever, and the block never stood.
func test_a_place_just_beside_a_chapters_ice_is_not_found_again_and_again() -> void:
	_open()
	for k: int in 6:
		_piece.call("_tend")
	var before: Transform3D = _piece.get("_spots")["breakfast"]
	var half: Vector3 = _piece.call("_size_of", "breakfast")
	var r: float = Vector2(half.x, half.z).length() + 0.4
	assert_lt(r, Blocks.TALE_M, "a small scene")
	var off: float = 20.0 + 5.0 + (r + Blocks.TALE_M) * 0.5
	var d: Vector3 = before.origin.normalized().rotated(before.basis.x.normalized(), off / _terrain.R)
	GameState.flags["rime_hall"] = {"ice": {"floor": [d.x, d.y, d.z, 20.0]}}
	_world.patch.global_position = before.origin
	for k: int in 12:
		_piece.call("_tend")
	var after: Variant = (_piece.get("_spots") as Dictionary).get("breakfast")
	assert_true(after is Transform3D, "it has a place and keeps it")
	if after is Transform3D:
		assert_gt(((after as Transform3D).origin.normalized() * _terrain.R).distance_to(d * _terrain.R), 25.0 + Blocks.TALE_M, "clear of the ice")


func test_no_trash_stays_inside_one_that_got_another_place() -> void:
	_open()
	var before: Vector3 = _go_to("letterbox").global_position
	var d: Vector3 = before.normalized()
	GameState.flags["rime_tracks"] = {"ice": {"f2": [d.x, d.y, d.z, 21.0]}}
	for k: int in 8:
		_piece.call("_tend")
	var b: Node3D = _go_to("letterbox")
	if b == null:
		return
	var at: Vector3 = b.global_position.normalized()
	assert_gt(b.global_position.distance_to(before), 21.0, "it stands somewhere else")
	assert_true((_piece.get("land") as Settled).cleared.any(func(c: Vector3) -> bool: return c.distance_to(at) * _terrain.R < 0.5), "the ground under it was cleared there too")


func test_nothing_is_left_behind() -> void:
	_open()
	_go_to("cake")
	_piece.free()
	await wait_physics_frames(2)
	var before: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	_open()
	var b: Node3D = _go_to("cake")
	_press()
	_run(10.0)
	assert_true(b.get("open_"))
	_piece.free()
	await wait_physics_frames(2)
	assert_lte(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), before + 1)
	assert_eq(_world.interactables.nearest(_world.patch.global_position), {})

extends "res://tests/support/rime_bots.gd"
## The crews' snow robots at Rime's bases (planet/planets/rime/fun/snow_bots.gd).

const Piece := preload("res://planet/planets/rime/fun/snow_bots.gd")
const FLAG: String = "rime_fun_snow_bots"


class Base extends "res://planet/planets/rime/fun/snow_bots.gd":
	var share: float = 1.0
	func _clean_share(_site: int) -> float:
		return share


func _piece(state: Dictionary = {}) -> Base:
	var p := Base.new()
	p.setup("snow_bots", {"grid": _grid, "terrain": _terrain, "cells": _cells, "hubs": [_grid.centers[_hub]], "keep_out": null}, null)
	_world.add_child(p)
	p.set_process(false)
	p.open_in(_world, state)
	return p


func _tend(p: Base, n: int = 8) -> void:
	for k: int in n:
		p._tries = 0.0
		p._tend()


func test_a_base_without_crew_or_with_dirty_ground_has_none() -> void:
	var p: Base = _piece()
	_tend(p)
	assert_eq(p._bots().size(), 0, "nobody is there to build one")
	_crew.spawn("scoopie", 0, _hub)
	p.share = 0.1
	_tend(p)
	assert_eq(p._bots().size(), 0, "too much trash about yet")
	assert_false(GameState.flags.has(FLAG), "and the save knows nothing of it")
	p.share = 0.5
	_tend(p)
	assert_eq(p._bots().size(), 1)
	assert_eq(str(p._bots()[0]["v"]), "pan", "the crew's own kind first")


func test_one_at_a_time_and_two_at_most() -> void:
	var p: Base = _piece()
	_crew.spawn("scoopie", 0, _hub)
	_tend(p, 20)
	assert_eq(p._bots().size(), 1, "the second is for another visit")
	_away()
	_tend(p)
	_stand_at(_terrain.ground(_grid.centers[_hub]))
	_tend(p, 20)
	assert_eq(p._bots().size(), 2)
	_away()
	_tend(p)
	_stand_at(_terrain.ground(_grid.centers[_hub]))
	_tend(p, 20)
	assert_eq(p._bots().size(), 2, "never a third at one base")
	assert_ne(p._bots()[0]["v"], p._bots()[1]["v"])


func test_never_before_lumis_eyes() -> void:
	var p: Base = _piece()
	_crew.spawn("scoopie", 0, _hub)
	var cam := Camera3D.new()
	_world.add_child(cam)
	cam.make_current()
	cam.fov = 58.0
	var here: Vector3 = _world.patch.global_position
	var up: Vector3 = here.normalized()
	var look: Vector3 = _world.patch.global_basis.x
	cam.look_at_from_position(here + up * 2.0, here + look * 20.0 + up, up)
	for turn: int in 25:
		var at: Variant = p._find_place(0)
		if at == null:
			continue
		assert_false(cam.is_position_in_frustum((at as Vector3) + up * 0.6), "not in the picture")
		assert_gt((at as Vector3).distance_to(here), 12.9, "and not beside him")
	assert_true(preload("res://planet/planets/rime/fun/bot_ground.gd").in_sight(p, here + look * 25.0, 1.8, 14.0))


func test_e_adds_three_things_and_a_reload_keeps_them() -> void:
	var p: Base = _piece()
	var u: Dictionary = _crew.spawn("scoopie", 0, _hub)
	assert_not_null(u["bot"])
	_tend(p)
	var n: Node3D = p._up[0]
	_stand_at(n.global_position + n.global_basis.x)
	for word: String in ["hat", "scarf", "button"]:
		assert_string_contains(_world.interactables.prompt(_world.patch.global_position), word)
		assert_true(_world.interactables.try_use(_world.patch.global_position))
	assert_eq(_world.interactables.prompt(_world.patch.global_position), "", "it has all it can carry")
	assert_eq(n.get_children().filter(func(c: Node) -> bool: return str(c.name).begins_with("Add")).size(), 3)
	# Through the save's own format and back.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags[FLAG]))
	p.free()
	var q: Base = _piece(saved)
	_tend(q, 2)
	assert_eq(q._up.size(), 1)
	assert_eq((q._up[0] as Node3D).get_children().filter(func(c: Node) -> bool: return str(c.name).begins_with("Add")).size(), 3)
	assert_almost_eq((q._up[0] as Node3D).global_position.distance_to(q._place(q._bots()[0])), 0.03, 0.02, "where it was")


func test_far_away_nothing_stands() -> void:
	var p: Base = _piece()
	_crew.spawn("scoopie", 0, _hub)
	_tend(p)
	assert_eq(p._up.size(), 1)
	assert_eq(_world.interactables.count(), 1)
	_away()
	_tend(p, 1)
	assert_eq(p._up.size(), 0)
	assert_eq(_world.interactables.count(), 0)
	await get_tree().process_frame
	assert_eq(p.get_child_count(), 0)
	assert_eq(p._bots().size(), 1, "but it is not forgotten")


func test_an_idle_robot_pats_one_and_goes_back_to_its_own_business() -> void:
	var p: Base = _piece()
	var u: Dictionary = _crew.spawn("scoopie", 0, _hub)
	_tend(p)
	var n: Node3D = p._up[0]
	_stand_at(n.global_position + n.global_basis.x * 6.0)
	var bot: SphereBot = u["bot"]
	bot.dir = (p.before(0) - n.global_basis.z * 5.0).normalized()
	bot._apply_transform(0.0)
	p._pat_in = 0.0
	var seen: Dictionary = {}
	var pats: int = 0
	for k: int in 500:
		_crew.tick(0.05)
		bot.step(0.05)
		if k % 6 == 0:
			p._tend()
		if p._visit != null:
			pats = maxi(pats, p._visit.pats)
		p._live(0.05)
		seen[str(u["mode"])] = true
		if pats > 0 and p._visit == null and u["mode"] == "idle":
			break
	assert_true(seen.has("hello"), "it was sent with the crew's own hello")
	assert_eq(pats, 3)
	assert_eq(str(u["mode"]), "idle")
	assert_lt(bot.global_position.distance_to(n.global_position), 3.2, "right before it")


func test_a_robot_with_work_is_left_alone_and_none_is_left_standing() -> void:
	var p: Base = _piece()
	var u: Dictionary = _crew.spawn("scoopie", 0, _hub)
	_tend(p)
	u["idle"] = ""
	u["mode"] = "go"
	p._idle[u["slot"]] = 60.0
	p._pat_in = 0.0
	p._look_for_pat()
	assert_null(p._visit)
	u["mode"] = "idle"
	u["idle"] = "zone clean"
	(u["bot"] as SphereBot).dir = (p.before(0) - (p._up[0] as Node3D).global_basis.z * 4.0).normalized()
	(u["bot"] as SphereBot)._apply_transform(0.0)
	p._idle[u["slot"]] = 60.0
	p._pat_in = 0.0
	p._look_for_pat()
	assert_not_null(p._visit)
	p.free()  # the planet is left halfway
	_crew.tick(0.05)
	_crew.tick(0.05)
	assert_ne(str(u["mode"]), "hello")


func test_every_shape_is_there_and_knows_its_places() -> void:
	for k: Array in Piece.KINDS:
		var mesh: ArrayMesh = load(Piece.SHAPE % k[0])
		assert_eq(mesh.get_surface_count(), 2, "%s: snow and scrap" % k[0])
		var points: Dictionary = mesh.get_meta("points")
		assert_true(points.has("hat") and points.has("button") and points.has("wide"), str(k[0]))
		assert_between(mesh.get_aabb().size.y, 0.7, 2.9, str(k[0]))

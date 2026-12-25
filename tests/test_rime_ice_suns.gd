extends GutTest
## Rime's ice suns (planet/planets/rime/ice_suns.gd): there is room for them outside the home camp, every bright
## thing can be reached, all of it is done with one key, a save keeps it at any moment, and it pays only once.

const Suns := preload("res://planet/planets/rime/ice_suns.gd")
const Props := preload("res://planet/planets/rime/ice_suns_props.gd")
const Hooks := preload("res://planet/planets/rime/hooks.gd")
const Outskirts := preload("res://planet/planets/rime/rime_outskirts.gd")
const FLAG := "rime_fun_ice_suns"


class World extends Node3D:
	var patch: Node3D
	var interactables: Interactables
	var sky_director: SkyDirector


## The real land, called settled at once (its meshes are not wanted here).
class Settled extends Node3D:
	var land: Node3D
	func is_settled() -> bool:
		return true
	func clear_disc(d: Vector3, r: float) -> void:
		land.call("clear_disc", d, r)
	func line_near(d: Vector3, r: float) -> bool:
		return land.call("line_near", d, r)


class Lights extends Node3D:
	var strength: float = 0.0
	var ready_: bool = true
	func can_start() -> bool:
		return true


class Fun extends Node:
	var pieces: Dictionary = {}
	var passing: String = ""
	var began: Array[String] = []
	func start(id: String) -> bool:
		began.append(id)
		passing = id
		return true


static var _grid: SphereGrid
static var _terrain: SphereTerrain
static var _hubs: Array[Vector3] = []
var _land: Settled
var _land_host: Node3D
var _cells: SphereCells
var _world: World
var _piece: Node3D
var _cubes: float = 0.0


func before_all() -> void:
	_grid = SphereGrid.for_freq(205)
	_terrain = SphereTerrain.new(_grid, 4471)
	_hubs.clear()
	for i: int in 16:  # sixteen bases spread evenly over the globe, a kilometre and more apart
		var y: float = 1.0 - (i + 0.5) / 8.0
		var a: float = i * 2.399963
		_hubs.append(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)))
	_land_host = Node3D.new()
	add_child(_land_host)
	var focus := Node3D.new()
	_land_host.add_child(focus)
	var real: Node3D = Outskirts.build(_land_host, _ctx(SphereCells.new(_grid.cell_count()), focus))
	real.set_process(false)
	real.call("_plan_all")
	_land = Settled.new()
	_land.land = real
	_land_host.add_child(_land)


func after_all() -> void:
	_land_host.free()


func before_each() -> void:
	JunkCube.planet_radius = _terrain.R
	GameState.flags.erase(FLAG)
	_cubes = GameState.get_currency("cubes").to_float()
	_cells = SphereCells.new(_grid.cell_count())
	_world = World.new()
	add_child(_world)
	_world.interactables = Interactables.new()
	_world.add_child(_world.interactables)
	_world.patch = Node3D.new()
	_world.add_child(_world.patch)
	_world.patch.global_position = _terrain.ground(_hubs[0])


func after_each() -> void:
	JunkCube.planet_radius = 0.0
	GameState.flags.erase(FLAG)
	GameState.currencies["cubes"] = BigNum.from_float(_cubes)
	_world.free()
	_world = null
	_piece = null


func _ctx(cells: SphereCells, focus: Node3D, seed_value: int = 4471) -> Dictionary:
	return {"planet": "rime", "grid": _grid, "terrain": _terrain, "cells": cells, "hubs": _hubs, "seed": seed_value, "keep_out": null, "focus": focus}


## Opens it with a state (as a save gives it) and lets it look for its place with Lumi in the camp.
func _open(p_state: Dictionary = {}, seed_value: int = 4471) -> void:
	if _piece != null:
		_piece.free()
	_piece = Suns.new()
	_piece.call("setup", "ice_suns", _ctx(_cells, _world.patch, seed_value), _land)
	_world.add_child(_piece)
	_piece.set_process(false)
	_piece.call("open_in", _world, p_state)
	for k: int in 60:
		if _piece.get("placed"):
			break
		_piece.call("_tend")


## What a save makes of it: text and back.
func _save_and_load() -> void:
	var kept: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags.get(FLAG, {})))
	GameState.flags[FLAG] = kept
	_open(kept)


func _spots() -> Array:
	return _piece.get("spots")


func _place() -> Transform3D:
	return _piece.get("place")


func _go(p: Vector3) -> void:
	_world.patch.global_position = p + p.normalized() * 0.3
	_piece.call("_tend")


func _go_to_tin(shape: int) -> void:
	_go(_place() * Vector3(Suns.TIN_X[shape], 0.0, 0.45))


func _go_to_frame() -> void:
	_go(_place() * Vector3(Suns.FRAME_X, 0.0, 1.2))


func _run(seconds: float) -> void:
	for k: int in int(seconds / 0.05):
		_piece.call("_live", 0.05)
		if k % 6 == 5:
			_piece.call("_tend")


func _press() -> bool:
	return _world.interactables.try_use(_world.patch.global_position)


func _prompt() -> String:
	return _world.interactables.prompt(_world.patch.global_position)


func _clean_all() -> void:
	_cells.junk.fill(0.0)
	_cells.state.fill(1)


func _earned() -> float:
	return GameState.get_currency("cubes").to_float() - _cubes


## Walks to it and picks it up, as a player does.
func _fetch(c: int) -> void:
	_go(_spots()[c])
	assert_eq(_prompt(), "E   " + str(_piece.call("_bright_words", c)))
	assert_true(_press())
	assert_true(_piece.call("is_found", c), "he has colour %d" % c)


## Fills a tin with what he found first and waits for the sun to hang.
func _make_sun(shape: int) -> void:
	_go_to_tin(shape)
	assert_eq(_prompt(), "E   " + ["fill the round tin", "fill the star tin", "fill the flower tin"][shape])
	assert_true(_press())
	assert_false(_piece.call("can_fill"), "one at a time")
	_run(4.0)


func _shapes() -> Array:
	return (_piece.call("suns") as Array).map(func(s: Array) -> Array: return [int(s[0]), int(s[1])])


# --- Where it stands ----------------------------------------------------------------------------------------

func test_there_is_room_outside_the_camp_and_every_thing_can_be_reached() -> void:
	_open()
	assert_true(_piece.get("placed"), "it has a place")
	var at: Vector3 = _place().origin
	var up: Vector3 = at.normalized()
	assert_between(_hubs[0].angle_to(up) * _terrain.R, 70.0, 155.0, "a short walk from the camp's middle")
	assert_almost_eq(_place().basis.y.dot(up), 1.0, 0.001, "upright")
	assert_gt(_place().basis.z.dot((_hubs[0] * _terrain.R - at).normalized()), 0.9, "it looks at the camp")
	assert_false(_land.line_near(up, 6.0), "off the trail")
	assert_eq(_spots().size(), 5)
	for c: int in 5:
		var p: Vector3 = _spots()[c]
		assert_between(p.distance_to(at), 12.0, 37.0, "colour %d lies some steps off" % c)
		assert_false(_land.line_near(p.normalized(), 2.0))
		for o: int in c:
			assert_gt((_spots()[o] as Vector3).distance_to(p), 8.5, "each in a place of its own")
		# The straight way from the frame: dry, and never steeper than he can walk (planet/sites/target_reach.gd).
		var before: Vector3 = _terrain.ground(at)
		var steps: int = ceili(p.distance_to(at) / 1.5)
		for k: int in range(1, steps + 1):
			var q: Vector3 = _terrain.ground(at.lerp(p, float(k) / steps))
			assert_ne(_cells.state[_grid.cell_at(q.normalized())], 5, "dry")
			assert_lt(absf(q.length() - before.length()) / maxf(before.distance_to(q), 0.1), TargetReach.MAX_RISE, "no cliff on the way to colour %d" % c)
			before = q


func test_nothing_of_it_stands_on_the_late_works() -> void:
	_open()
	var home := Transform3D(SphereGrid.frame(_hubs[0]), _terrain.ground(_hubs[0]))
	assert_gt(LateWorks.defs("rime").size(), 0)
	for d: Dictionary in LateWorks.defs("rime"):
		var mid: Vector3 = _terrain.ground((home * Vector3(float(d["pos"][0]), 0, float(d["pos"][1]))).normalized())
		var small: float = minf(float(d["size"][0]), float(d["size"][1])) * 0.5
		assert_gt(_place().origin.distance_to(mid), small + 5.0, "clear of %s" % d["id"])
		for p: Vector3 in _spots():
			assert_gt(p.distance_to(mid), small, "clear of %s" % d["id"])


func test_the_same_planet_gives_the_same_place_and_nobody_met_means_nothing_saved() -> void:
	_open()
	var first: Transform3D = _place()
	var things: Array = _spots().duplicate()
	assert_false(GameState.flags.has(FLAG))
	_open()
	assert_true(first.is_equal_approx(_place()))
	assert_eq(_spots(), things)


func test_once_met_it_never_moves() -> void:
	_open()
	_go_to_frame()
	_piece.call("_tend")
	assert_true(bool(GameState.flags[FLAG]["met"]), "met")
	var first: Transform3D = _place()
	var things: Array = _spots().duplicate()
	var kept: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags[FLAG]))
	_world.patch.global_position = _terrain.ground(_hubs[0])
	_open(kept, 9001)  # another seed would look elsewhere
	assert_lt(first.origin.distance_to(_place().origin), 0.05)
	assert_gt(first.basis.z.dot(_place().basis.z), 0.9999)
	for c: int in 5:
		assert_lt((things[c] as Vector3).distance_to(_spots()[c]), 0.05)


# --- Playing it ---------------------------------------------------------------------------------------------------

func test_junk_hides_the_bright_things_until_it_is_cleaned() -> void:
	_open()
	_go_to_frame()
	var things: Array = _piece.get("_things")
	assert_eq(things.filter(func(n: Variant) -> bool: return n != null).size(), 0, "all under the junk")
	watch_signals(EventBus)
	_go(_spots()[2])
	assert_eq(_prompt(), "", "nothing to take yet")
	assert_signal_emit_count(EventBus, "toast", 1, "he is told why")
	_piece.call("_tend")
	assert_signal_emit_count(EventBus, "toast", 1, "once")
	_cells.set_junk(_grid.cell_at((_spots()[2] as Vector3).normalized()), 0.0)
	_piece.call("_tend")
	assert_eq(_prompt(), "E   take the orange peel", "clean ground shows it")


func test_all_five_suns_from_the_first_step_to_the_last() -> void:
	_clean_all()
	_open()
	_go_to_frame()
	assert_eq(_prompt(), "", "no suns to swing yet")
	_go_to_tin(1)
	assert_eq(_prompt(), "", "nothing to put in the tins")
	_go(_place() * Vector3(1.1, 0.0, 1.4))
	assert_eq(_prompt(), "E   read the lid")
	assert_true(_press(), "(there is no page to show in this bare world)")
	for c: int in [3, 0]:
		_fetch(c)
	assert_eq(_piece.call("hand"), [3, 0])
	_make_sun(Props.STAR)
	_make_sun(Props.FLOWER)
	assert_eq(_shapes(), [[3, Props.STAR], [0, Props.FLOWER]])
	assert_false(_piece.call("can_fill"), "his hands are empty")
	assert_eq(_earned(), 0.0)
	for c: int in [4, 1, 2]:
		_fetch(c)
	_make_sun(Props.ROUND)
	_make_sun(Props.STAR)
	assert_false(_piece.call("is_done"))
	_make_sun(Props.FLOWER)
	assert_true(_piece.call("is_done"))
	assert_eq(_shapes(), [[3, 1], [0, 2], [4, 0], [1, 1], [2, 2]], "each in the shape he chose")
	assert_almost_eq(_earned(), float(Suns.REWARD), 0.01, "a small thank-you, once")
	assert_eq((_piece.get("_discs") as Dictionary).size(), 5, "five suns hang there")
	for c: int in 5:
		var sun: Node3D = _piece.get("_discs")[c]
		var at: Vector3 = _place().affine_inverse() * sun.global_position
		assert_almost_eq(at.y, Props.RAIL_M - Props.DROP_M, 0.12, "on its hook")
		assert_almost_eq(at.x, Suns.hook_x(c), 0.3)
	_run(8.0)
	_go_to_tin(1)
	assert_eq(_prompt(), "", "nothing more to make")
	_go_to_frame()
	assert_eq(_prompt(), "E   set the suns swinging")


func test_it_cannot_be_done_or_paid_twice() -> void:
	_clean_all()
	_open({"hand": [0, 0, 1.0, 9], "suns": [[1.0, 2.0], [1, 0], [2, 7]]})
	assert_eq(_piece.call("hand"), [0], "no colour is there twice, and none that does not exist")
	assert_eq(_shapes(), [[1, 2], [2, 2]])
	_go(_spots()[0])
	assert_eq(_prompt(), "", "what he carries is not lying there too")
	_go(_spots()[1])
	assert_eq(_prompt(), "", "nor what hangs")
	for c: int in [3, 4]:
		_fetch(c)
	for k: int in 3:
		_make_sun(k)
	assert_true(_piece.call("is_done"))
	assert_almost_eq(_earned(), float(Suns.REWARD), 0.01)
	_piece.call("fill", 0)
	_piece.call("take", 0)
	assert_eq(_shapes().size(), 5)
	_save_and_load()
	_go_to_tin(0)
	_piece.call("fill", 0)
	_run(3.0)
	assert_eq(_shapes().size(), 5)
	assert_almost_eq(_earned(), float(Suns.REWARD), 0.01, "a loaded save does not pay again")


func test_the_tune_follows_the_shapes() -> void:
	_clean_all()
	_open({"suns": [[0, Props.ROUND], [1, Props.STAR], [2, Props.FLOWER]]})
	_go_to_frame()
	assert_eq(_prompt(), "E   set the suns swinging")
	assert_true(_press())
	var tune: Array = _piece.get("_tune")
	assert_eq(tune.map(func(n: Array) -> int: return n[1]), [0, 1, 1, 2, 2], "one stroke, two, and one that opens")
	assert_eq(int(tune[4][2]), int(tune[3][2]) + 12)
	assert_eq(_prompt(), "", "it plays")
	_run(3.0)
	assert_eq(_prompt(), "E   set the suns swinging", "and can be played again")


# --- Saving ---------------------------------------------------------------------------------------------------------

func test_a_save_half_way_goes_on_where_it_was() -> void:
	_clean_all()
	_open()
	for c: int in [2, 4]:
		_fetch(c)
	_make_sun(Props.FLOWER)
	var at: Transform3D = _place()
	_save_and_load()
	assert_true(_piece.get("placed"), "it stands at once")
	assert_lt(at.origin.distance_to(_place().origin), 0.05)
	assert_eq(_piece.call("hand"), [4])
	assert_eq(_shapes(), [[2, Props.FLOWER]])
	_go_to_frame()
	assert_true((_piece.get("_discs") as Dictionary).has(2), "the sun he made hangs there")
	for c: int in [2, 4]:
		_go(_spots()[c])
		assert_eq(_prompt(), "", "colour %d is not there again" % c)
	for c: int in [0, 1, 3]:
		_fetch(c)
	for k: int in 4:
		_make_sun(k % 3)
	assert_true(_piece.call("is_done"))
	assert_almost_eq(_earned(), float(Suns.REWARD), 0.01)


func test_a_quit_while_the_last_sun_sets_loses_nothing() -> void:
	_clean_all()
	_open({"suns": [[0, 0], [1, 1], [2, 2], [3, 0]], "hand": [4]})
	_go_to_tin(1)
	assert_true(_press())
	_run(0.5)
	assert_false((_piece.get("_setting") as Dictionary).is_empty(), "it is still in its tin")
	_save_and_load()
	assert_true(_piece.call("is_done"))
	assert_eq(_shapes().size(), 5)
	assert_almost_eq(_earned(), float(Suns.REWARD), 0.01, "paid with the sun, not with the picture")
	_go_to_frame()
	assert_eq((_piece.get("_discs") as Dictionary).size(), 5)


func test_it_goes_when_he_is_far_and_comes_back() -> void:
	_clean_all()
	_open({"suns": [[0, 0]], "hand": [1]})
	_go_to_frame()
	assert_gt(_world.interactables.count(), 4)
	_go_to_tin(0)
	assert_true(_press())
	_run(0.4)
	_go(_terrain.ground(_hubs[5]))
	assert_null(_piece.get("_stand"), "taken down")
	assert_eq(_world.interactables.count(), 0, "and nothing of it can be used")
	_run(1.0)
	_go_to_frame()
	assert_eq((_piece.get("_discs") as Dictionary).size(), 2, "the sun he left in the tin hangs too")
	assert_eq(_prompt(), "E   set the suns swinging")


# --- The northern lights -----------------------------------------------------------------------------------------------

func test_the_northern_lights_answer_all_five_once() -> void:
	_world.sky_director = SkyDirector.new()
	_world.add_child(_world.sky_director)
	_world.sky_director.set_process(false)
	_world.sky_director.daylight = 1.0
	var fun := Fun.new()
	var lights := Lights.new()
	_world.add_child(fun)
	_world.add_child(lights)
	fun.add_to_group("planet_fun")
	fun.pieces["lights"] = lights
	_open({"met": true, "suns": [[0, 0], [1, 1], [2, 2], [3, 0]]})
	_go_to_frame()
	_run(1.0)
	assert_eq(fun.began.size(), 0, "not for four")
	var ice: StandardMaterial3D = _piece.get("_ices")[0]
	assert_almost_eq(ice.emission_energy_multiplier, 0.0, 0.001, "by day they do not glow")
	assert_true((_piece.get("_spills")[0][0] as Node3D).visible, "they lay their colours on the snow")
	_open({"met": true, "done": true, "suns": [[0, 0], [1, 1], [2, 2], [3, 0], [4, 1]]})
	_world.sky_director.daylight = 0.0
	_go_to_frame()
	_run(1.0)
	assert_eq(fun.began, ["lights"] as Array[String])
	assert_true(bool(GameState.flags[FLAG]["answered"]))
	ice = _piece.get("_ices")[0]
	var alone: float = ice.emission_energy_multiplier
	assert_gt(alone, 0.1, "by night they shine a little")
	lights.strength = 1.0
	var most: float = 0.0
	for k: int in 40:
		_run(0.2)
		most = maxf(most, ice.emission_energy_multiplier)
	assert_gt(most, alone * 2.0, "and more under the lights")
	fun.passing = ""
	lights.strength = 0.0
	_run(2.0)
	assert_eq(fun.began.size(), 1, "they are asked only once")


# --- In the game ---------------------------------------------------------------------------------------------------------

func test_rime_has_them() -> void:
	_world.process_mode = Node.PROCESS_MODE_DISABLED
	assert_not_null(Hooks.outskirts(_world, _ctx(_cells, _world.patch)))
	var it: Node = _world.get_node_or_null("Fun_ice_suns")
	assert_not_null(it, "the planet's hook puts them there")
	if it != null:
		assert_same(it.get("world"), _world, "in the world Lumi walks in")


func test_every_shape_and_colour_has_its_model() -> void:
	for shape: int in 3:
		for mesh: Mesh in [Props.tin(shape), Props.ice(shape), Props.spill(shape)]:
			assert_gt(mesh.get_faces().size(), 100)
		var box: AABB = Props.ice(shape).get_aabb()
		assert_almost_eq(box.size.y, 0.105, 0.02, "as thick as its tin is deep")
		assert_lt(box.size.x, Props.tin(shape).get_aabb().size.x, "a sun fits its tin")
		var n: PackedVector3Array = Props.ice(shape).surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		var v: PackedVector3Array = Props.ice(shape).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var wrong: int = 0
		for i: int in v.size():
			wrong += int(absf(v[i].y) > 0.045 and v[i].y * n[i].y <= 0.0)
		assert_eq(wrong, 0, "its faces look outward")
	for c: int in 5:
		assert_gt(Props.thing(c).get_faces().size(), 30)
		var inside: AABB = Props.inside(c).get_aabb()
		assert_lt(maxf(inside.size.x, inside.size.z), Props.SUN_R * 1.2, "what is in a sun stays in it")

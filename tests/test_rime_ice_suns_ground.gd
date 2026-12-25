extends GutTest
## The ice suns (planet/planets/rime/ice_suns.gd) on Rime's real ground, as the game lays it out: its survey, its
## sixteen bases, its trail, its frozen moments and its junk. They find room by the home camp, and Lumi can walk to
## them and to every bright thing.

const Suns := preload("res://planet/planets/rime/ice_suns.gd")
const Outskirts := preload("res://planet/planets/rime/rime_outskirts.gd")
const IceBlocks := preload("res://planet/planets/rime/fun/ice_blocks.gd")
const FLAG := "rime_fun_ice_suns"


class Orbit extends Node:
	var globe: OrbitPlanet


class World extends Node3D:
	var patch: Node3D
	var interactables: Interactables
	var orbit: Orbit
	var field: SphereField


## The real land, called settled at once (its meshes are not wanted here).
class Settled extends Node3D:
	var land: Node3D
	var _edges: Array:
		get:
			return land.get("_edges")
	func is_settled() -> bool:
		return true
	func clear_disc(d: Vector3, r: float) -> void:
		land.call("clear_disc", d, r)
	func line_near(d: Vector3, r: float) -> bool:
		return land.call("line_near", d, r)
	func _dir(e: Dictionary, s: float, lat: float) -> Vector3:
		return land.call("_dir", e, s, lat)


class Fun extends Node:
	var pieces: Dictionary = {}
	var passing: String = ""


var _globe: OrbitPlanet
var _world: World
var _blocks: Node3D
var _piece: Node3D


func before_all() -> void:
	GameState.flags.erase(FLAG)
	var spec: Dictionary = GlobeSpec.of("rime")
	var seed_v: int = int(spec["seed"])
	# The data of the globe, as OrbitPlanet.build() makes it, without its meshes.
	_globe = OrbitPlanet.new()
	_globe.seed_value = seed_v
	_globe.spec = spec
	_globe.planet_id = "rime"
	_globe.mix = PlanetCfg.block("rime", "mix")
	_globe.grid = SphereGrid.for_freq(int(spec["frequency"]), GlobeSpec.HEX_M)
	_globe.planet = PlanetData.new(seed_v, maxi(SphereGrid.level_of_freq(int(spec["frequency"])), 0), GlobeSpec.HEX_M, GeoSphere.from_grid(_globe.grid))
	_globe.planet.mix = _globe.mix
	_globe.planet.generate()
	var heights: PackedFloat32Array = _globe.planet.elevation.duplicate()
	heights.sort()
	_globe.terrain = SphereTerrain.new(_globe.grid, seed_v)
	_globe.terrain.set_cell_elevation(_globe.planet.elevation, 14.0, heights[int(heights.size() * float(_globe.mix.get("water_fraction", 0.25)))])
	_globe.cells = SphereCells.new(_globe.planet.cell_count())
	_globe.cells.junk = _globe.planet.junk.duplicate()
	_globe.cells.state = _globe.planet.state.duplicate()
	_globe.cells.biome = _globe.planet.biome.duplicate()
	_globe._place_hubs(int(spec["hub_count"]), true)
	_globe.cells.refresh_all()
	_globe.field = SphereField.new(_globe.grid, _globe.terrain, _globe.cells, seed_v)
	var keep: YardKeepOut = _globe.outskirts_keep_out()

	JunkCube.planet_radius = _globe.terrain.R
	var hubs: Array[Vector3] = []
	for s: Dictionary in _globe.sites:
		hubs.append((s["dir"] as Vector3).normalized())
	_world = World.new()
	add_child(_world)
	_world.field = _globe.field
	_world.orbit = Orbit.new()
	_world.orbit.globe = _globe
	_world.add_child(_world.orbit)
	_world.interactables = Interactables.new()
	_world.add_child(_world.interactables)
	_world.patch = Node3D.new()
	_world.add_child(_world.patch)
	_world.patch.global_position = _globe.terrain.ground(hubs[0])
	var ctx: Dictionary = {"planet": "rime", "grid": _globe.grid, "terrain": _globe.terrain, "cells": _globe.cells, "hubs": hubs, "seed": seed_v, "keep_out": keep, "focus": _world.patch}
	var land: Node3D = Outskirts.build(_world, ctx)
	land.set_process(false)
	land.call("_plan_all")
	var settled := Settled.new()
	settled.land = land
	_world.add_child(settled)

	var fun := Fun.new()
	_world.add_child(fun)
	_blocks = _add(IceBlocks, "ice_blocks", ctx, settled)
	fun.pieces["ice_blocks"] = _blocks
	fun.add_to_group("planet_fun")
	_piece = _add(Suns, "ice_suns", ctx, settled)
	for k: int in 80:
		_blocks.call("_tend")
		_piece.call("_tend")


func _add(script: GDScript, id: String, ctx: Dictionary, land: Node3D) -> Node3D:
	var p: Node3D = script.new()
	p.call("setup", id, ctx, land)
	_world.add_child(p)
	p.set_process(false)
	p.call("open_in", _world, {})
	return p


func after_all() -> void:
	JunkCube.planet_radius = 0.0
	GameState.flags.erase(FLAG)
	_world.free()
	_globe.free()


func _place() -> Transform3D:
	return _piece.get("place")


func test_there_is_room_for_them_by_the_real_home_camp() -> void:
	assert_eq(_globe.sites.size(), 16, "the real bases")
	assert_true(_piece.get("placed"), "they have a place")
	assert_eq((_piece.get("spots") as Array).size(), 5)
	var home: Transform3D = _globe.sites[0]["transform"]
	var at: Vector3 = home.affine_inverse() * _place().origin
	gut.p("the ice suns stand %d m from the middle of the home camp, at %d, %d in its frame, after %d tries" % [int(Vector2(at.x, at.z).length()), int(at.x), int(at.z), int(_piece.get("_tries"))])
	assert_between(Vector2(at.x, at.z).length(), 70.0, 160.0)
	assert_lt(int(_piece.get("_tries")), 200, "found with ease")
	for spot: Variant in (_blocks.get("_spots") as Dictionary).values():
		if spot is Transform3D:
			assert_gt((spot as Transform3D).origin.distance_to(_place().origin), 11.0, "clear of the frozen moments")


func test_he_can_walk_from_the_camp_to_the_frame_and_on_to_every_thing() -> void:
	var reach: TargetReach = TargetReach.for_field(_globe.field)
	assert_eq(reach.reach(_place().origin), "")
	var from: Vector3 = _globe.sites[0]["dir"]
	_walk(from, _place().origin.normalized(), reach, "the frame")
	for c: int in 5:
		var p: Vector3 = _piece.get("spots")[c]
		assert_eq(reach.reach(p), "", "colour %d" % c)
		_walk(_place().origin.normalized(), p.normalized(), reach, "colour %d" % c)


## The straight way there is free: dry, not steep, no building of the land on it.
func _walk(from: Vector3, to: Vector3, reach: TargetReach, what: String) -> void:
	var steps: int = ceili(from.angle_to(to) * _globe.terrain.R / 2.0)
	var wrong: Array[String] = []
	for k: int in range(1, steps + 1):
		var why: String = reach.why(from.slerp(to, float(k) / steps))
		if why != "":
			wrong.append("%s after %d m" % [why, k * 2])
	assert_eq(wrong, [] as Array[String], "the way to %s" % what)


func test_real_junk_hides_a_bright_thing_until_it_is_gone() -> void:
	_world.patch.global_position = _place().origin
	for k: int in 3:
		_piece.call("_tend")
	assert_not_null(_piece.get("_stand"), "it stands")
	var hidden: int = 0
	for c: int in 5:
		var p: Vector3 = _piece.get("spots")[c]
		var cell: int = _globe.grid.cell_at(p.normalized())
		if not _globe.cells.is_dirty(cell):
			assert_true(_piece.call("uncovered", c), "colour %d lies on clean snow" % c)
			continue
		assert_false(_piece.call("uncovered", c), "colour %d: its junk is not laid out yet" % c)
		_globe.field.materialize(cell)
		hidden += int(not bool(_piece.call("uncovered", c)))
		_globe.cells.set_junk(cell, 0.0)
		assert_true(_piece.call("uncovered", c), "colour %d comes out when its ground is clean" % c)
	gut.p("%d of the 5 things lie under junk" % hidden)
	_piece.call("_tend")
	assert_eq((_piece.get("_things") as Array).filter(func(n: Variant) -> bool: return n != null).size(), 5, "all five can be taken")

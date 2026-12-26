extends GutTest
## What wants a lift on the later planets (planet/sites/road_folk_lifts.gd) on each planet's real ground, as a new
## game makes it: its survey, its bases, the roads and buildings between them and its race courses. The bases' own
## houses are not built here, so what stands in their yards is only to be seen in the game.

const Lifts := preload("res://planet/sites/road_folk_lifts.gd")
const Way := preload("res://planet/races/race_way.gd")
const COURSES: String = "res://data/race_courses/%s.json"
## These wait near a base whose roads begin within their reach. Round the others there is open ground only.
const BY_A_ROAD: Array[String] = ["boat", "vane", "ball", "shovel", "bolts"]


class World extends Node3D:
	var field: SphereField
	var patch: Node3D


## The real thing, with every base's pad there from the start.
class Real extends "res://planet/sites/road_folk_lifts.gd":
	func _yard(i: int) -> Transform3D:
		return sm.sites[i]["transform"]


var _saved: Dictionary
var _keep_free: Callable


func before_each() -> void:
	_saved = GameState.to_dict()
	_keep_free = TrashPileView.keep_free
	GameState.new_game()


func after_each() -> void:
	TrashPileView.keep_free = _keep_free
	GameState.from_dict(_saved)


func test_ochre() -> void:
	_check("ochre", 8, func(world: World, ctx: Dictionary) -> Node3D:
		var land := OchreHinter.new()
		world.add_child(land)
		land.setup(ctx["grid"], ctx["terrain"], ctx["cells"], ctx["hubs"], ctx["seed"], ctx["keep_out"])
		land._finish_plan()
		return land)


func test_tidewell() -> void:
	_check("tidewell", 12, func(world: World, ctx: Dictionary) -> Node3D:
		var land: Node3D = (load("res://planet/planets/tidewell/outskirts_field.gd") as GDScript).new()
		world.add_child(land)
		land.call("setup", ctx)
		return land)


func test_rime() -> void:
	_check("rime", 16, func(world: World, ctx: Dictionary) -> Node3D:
		var land: Node3D = (load("res://planet/planets/rime/rime_outskirts.gd") as GDScript).call("build", world, ctx)
		land.call("_plan_all")
		return land)


func test_anvil() -> void:
	_check("anvil", 20, func(world: World, ctx: Dictionary) -> Node3D:
		var land := AnvilOutskirtsField.new()
		world.add_child(land)
		land.setup(ctx)
		return land)


## The data of a new game's globe, as OrbitPlanet.build() makes it, without its meshes.
func _globe(pid: String) -> OrbitPlanet:
	var spec: Dictionary = GlobeSpec.of(pid)
	var freq: int = int(spec["frequency"])
	var g := OrbitPlanet.new()
	g.spec = spec
	g.planet_id = pid
	g.seed_value = int(spec["seed"])
	g.mix = PlanetCfg.block(pid, "mix")
	g.grid = SphereGrid.for_freq(freq, GlobeSpec.HEX_M)
	g.planet = PlanetData.new(g.seed_value, maxi(SphereGrid.level_of_freq(freq), 0), GlobeSpec.HEX_M, GeoSphere.from_grid(g.grid))
	g.planet.mix = g.mix
	g.planet.generate()
	var heights: PackedFloat32Array = g.planet.elevation.duplicate()
	heights.sort()
	g.terrain = SphereTerrain.new(g.grid, g.seed_value)
	g.terrain.set_cell_elevation(g.planet.elevation, 14.0, heights[int(heights.size() * float(g.mix.get("water_fraction", 0.25)))])
	g.cells = SphereCells.new(g.planet.cell_count())
	g.cells.junk = g.planet.junk.duplicate()
	g.cells.state = g.planet.state.duplicate()
	g.cells.biome = g.planet.biome.duplicate()
	g._place_hubs(int(spec["hub_count"]), true)
	g.field = SphereField.new(g.grid, g.terrain, g.cells, g.seed_value)
	return g


## The planet's races with their laid courses, asked as the game asks them.
func _races(pid: String, r_m: float) -> Races:
	var races: Races = autofree(Races.new())
	var laid: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(COURSES % pid))["courses"]
	for def: Dictionary in Races.all():
		if laid.has(def["id"]):
			var pts := PackedVector3Array()
			for a: Array in laid[def["id"]]["way"]:
				pts.append(Vector3(a[0], a[1], a[2]).normalized())
			races.defs.append(def)
			races._ways[def["id"]] = Way.new(pts, r_m)
	return races


func _check(pid: String, bases: int, build_land: Callable) -> void:
	var globe := _globe(pid)
	assert_eq(globe.sites.size(), bases, "the real bases")
	var hubs: Array[Vector3] = []
	for site: Dictionary in globe.sites:
		hubs.append((site["dir"] as Vector3).normalized())
	var r_m: float = globe.terrain.R
	var world := World.new()
	add_child(world)
	world.field = globe.field
	world.patch = Node3D.new()
	world.add_child(world.patch)
	world.patch.global_position = globe.terrain.ground(hubs[0])
	var keep := globe.outskirts_keep_out()
	var land: Node3D = build_land.call(world, {"planet": pid, "grid": globe.grid, "terrain": globe.terrain, "cells": globe.cells,
		"hubs": hubs, "seed": globe.seed_value, "keep_out": keep, "focus": world.patch, "prewarm": false})
	land.set_process(false)
	var races := _races(pid, r_m)
	assert_gt(races.defs.size(), 1, "the races are asked too")
	TrashPileView.keep_free = races._on_a_course

	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.w = world
	orbit.globe = globe
	orbit.sites = autofree(OrbitSites.new())
	orbit.sites.so = orbit
	orbit.sites.sm = autofree(SiteManager.new())
	orbit.sites.sm.planet_id = pid
	orbit.sites.sm.sites = globe.sites
	orbit.sites.outskirts = land
	var lifts := Real.new()
	lifts.orbit = orbit
	lifts.sm = orbit.sites.sm
	lifts.setup(pid, globe.terrain)
	world.add_child(lifts)

	for id: String in lifts.folk:
		var from: int = int(lifts.folk[id]["from"])
		lifts._lumi_at = lifts._yard(from).origin
		var looks: int = 0
		while looks < 1500 and not Lifts.kept(id).has("at"):
			lifts._seek(id)
			looks += 1
		var at := lifts._kept_dir(id)
		assert_ne(at, Vector3.ZERO, "%s: %s finds a place" % [pid, id])
		if at == Vector3.ZERO:
			continue
		# Whatever is decided about the land round it only now must keep off it as well.
		for c: int in globe.grid.cells_within(at, 60.0):
			land.call("ensure_decided", c)
		var by_road: bool = false
		for c: int in globe.grid.cells_around(globe.grid.cell_at(at), 1):  # a place may lie a step past its hex's edge
			by_road = by_road or bool(land.call("is_track_cell", c))
		var out_m: float = hubs[from].angle_to(at) * r_m
		gut.p("%s: %s waits %.0f m from the pad of base %d, %s, found after %d looks (%.0f s)" % [pid, id, out_m, from, "by a road" if by_road else "on open ground", looks, looks * 0.25])
		var reach := TargetReach.for_field(globe.field)
		assert_eq(reach.why(at), "", "%s: no water, wall or slope" % id)
		assert_eq(reach.reach(globe.terrain.ground(at)), "", "%s: Lumi can walk to it" % id)
		assert_false(keep.blocks(at), "%s: off the lane, clear of what stands between the bases" % id)
		assert_false(land.has_method("on_road") and bool(land.call("on_road", at)), "%s: not on the road" % id)
		assert_eq(orbit.sites.stranded_land(globe.terrain.ground(at)), 0, "%s: on no islet" % id)
		assert_false(races._on_a_course(at, Lifts.ROOM_M - 0.1), "%s: on no race course" % id)
		assert_lt(out_m, float(lifts.folk[id]["out_m"]) + Lifts.SPREAD_M + 7.0, id)
		for i: int in hubs.size():
			assert_gt(hubs[i].angle_to(at) * r_m, Lifts.MIN_M - 7.0, "%s: outside the yard of base %d" % [id, i])
		if id in BY_A_ROAD:
			assert_true(by_road, "%s stands by a road" % id)
	world.free()
	globe.free()

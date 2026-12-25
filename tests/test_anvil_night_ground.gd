extends GutTest
## Night shift's ground (planet/planets/anvil/night_shift.gd hold_ground) on Anvil's real globe with its real
## bases: the land round the bases, the ball run and the outposts leave its streets, cables and substation free.
## And the card: a save from before the chapter was in the route keeps its place.

const Night := preload("res://planet/planets/anvil/night_shift.gd")
const BallRun := preload("res://planet/planets/anvil/ball_run.gd")
const Hooks := preload("res://planet/planets/anvil/hooks.gd")
const HUB := Vector3(-0.833647, -0.321598, 0.449008)  # tests/test_anvil_night_play.gd plays there
const SITE: int = 2
const STEPS: Array[String] = ["anvil_night_fuses", "anvil_night_line1", "anvil_night_street", "anvil_night_line2",
	"anvil_night_share", "anvil_night_line3", "anvil_night_on"]

static var _ground: Dictionary = {}


func before_all() -> void:
	var entry: Dictionary = AnvilEnv.planet_entry()
	var spec: Dictionary = entry["globe"]
	var freq: int = int(spec["frequency"])
	var seed_v: int = int(spec["seed"])
	var grid: SphereGrid = SphereGrid.for_freq(freq, GlobeSpec.HEX_M)
	var planet := PlanetData.new(seed_v, SphereGrid.level_of_freq(freq), GlobeSpec.HEX_M, GeoSphere.from_grid(grid))
	planet.mix = entry["mix"]
	planet.generate()
	var heights: PackedFloat32Array = planet.elevation.duplicate()
	heights.sort()
	var terrain := SphereTerrain.new(grid, seed_v)
	terrain.set_cell_elevation(planet.elevation, 14.0, heights[int(heights.size() * float(entry["mix"]["water_fraction"]))])
	var cells := SphereCells.new(planet.cell_count())
	cells.junk = planet.junk.duplicate()
	cells.state = planet.state.duplicate()
	var globe := OrbitPlanet.new()  # only for how it picks its bases
	globe.planet = planet
	globe.grid = grid
	var picks: Array[int] = globe._hub_picks(int(spec["hub_count"]))
	globe.free()
	var hubs: Array[Vector3] = []
	var pads: Array[Dictionary] = []
	var wet := func(c: int) -> bool: return cells.state[c] == OrbitPlanet.WATER
	for i: int in picks.size():  # as OrbitPlanet._place_hubs
		var r: float = OrbitPlanet.START_SITE_M if i == 0 else OrbitPlanet.HUB_SITE_M
		var s: Dictionary = terrain.reserve_site(picks[i], r, OrbitPlanet.SITE_BLEND_M, wet)
		if s.is_empty():
			s = terrain.reserve_site(picks[i], r, OrbitPlanet.SITE_BLEND_M)
		for c: int in s.get("cells", []):
			cells.set_flag(c, SphereCells.F_SITE)
		hubs.append(grid.centers[picks[i]])
		pads.append(s)
	_ground = {"grid": grid, "terrain": terrain, "cells": cells, "hubs": hubs, "pads": pads, "seed": seed_v}


func after_all() -> void:
	_ground = {}


## What OrbitSites hands the hook, with another seed for the land when asked.
func _ctx(seed_v: int) -> Dictionary:
	return {"planet": "anvil", "grid": _ground["grid"], "terrain": _ground["terrain"], "cells": _ground["cells"], "hubs": _ground["hubs"],
		"seed": seed_v, "keep_out": YardKeepOut.for_ground(_ground["pads"][0], _ground["terrain"]), "prewarm": false}


## The land that reaches Furnace Row, planned.
func _land(ctx: Dictionary) -> Array[AnvilOutskirtsField.Piece]:
	var field: AnvilOutskirtsField = autofree(AnvilOutskirtsField.new())
	field.setup(ctx)
	var out: Array[AnvilOutskirtsField.Piece] = []
	for i: int in field.links.size():
		var l: AnvilOutskirtsField.Link = field.links[i]
		if l.ia == SITE or l.ib == SITE:
			field._finish(i)
			out.append_array(l.pieces)
	return out


func _numbers() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(Night.PATH))


func _frame() -> Transform3D:
	return Night._base_frame(_ground["terrain"], _ground["hubs"][SITE])


func _foot(name_: String, at: Vector2, yaw: float, size: Vector2) -> AnvilOutskirtsField.Piece:
	var p := AnvilOutskirtsField.Piece.new()
	p.piece = name_
	p.xf = Night._level(_ground["terrain"], _frame(), at, yaw)
	p.size = size
	p.reach = size.length() * 0.5
	return p


## What the chapter puts up, as footprints: hut, houses, heaps, hall; and what he walks to: drums, fuses, pylons.
func _things(walls_only: bool = false) -> Array[AnvilOutskirtsField.Piece]:
	var c: Dictionary = _numbers()
	var out: Array[AnvilOutskirtsField.Piece] = [_foot("hut", Night._v(c["hut"]["at"]), float(c["hut"]["yaw"]), Vector2(6.3, 5.3)),
		_foot("hall", Night._v(c["hall"]["at"]), float(c["hall"]["yaw"]), Vector2(float(c["hall"]["size"][0]), float(c["hall"]["size"][2])))]
	for p: Dictionary in c["pieces"]:
		out.append(_foot(p["id"], Night._v(p["at"]), float(p["yaw"]), AnvilOutskirts.footprint(str(p["piece"]))))
	if walls_only:
		return out
	for f: Dictionary in c["fuses"]:
		out.append(_foot("fuse", Night._v(f["at"]), 0.0, Vector2(2, 2)))
	for id: String in c["lines"]:
		out.append(_foot("drum of " + id, Night._v(c["lines"][id]["drum"]), 0.0, Vector2(3, 3)))
		for p: String in c["lines"][id]["pylons"]:
			out.append(_foot("pylon " + p, Night._v(c["lines"][id]["pylons"][p]), 0.0, Vector2(2, 2)))
	return out


func _in_the_way(land: Array[AnvilOutskirtsField.Piece], things: Array[AnvilOutskirtsField.Piece], lines: bool) -> Array[String]:
	var out: Array[String] = []
	for p: AnvilOutskirtsField.Piece in land:
		if AnvilOutskirts.LINE.has(p.piece) != lines:
			continue
		for t: AnvilOutskirtsField.Piece in things:
			if p.xf.origin.distance_to(t.xf.origin) < p.reach + t.reach and AnvilOutskirtsField.gap(p, t) <= 0.0:
				out.append("%s on %s" % [p.piece, t.piece])
	return out


func test_furnace_row_is_where_the_chapter_was_measured() -> void:
	assert_gt((_ground["hubs"][SITE] as Vector3).dot(HUB.normalized()), 0.999999, "the base the other tests play at")


func test_the_land_leaves_the_streets_free() -> void:
	var things: Array[AnvilOutskirtsField.Piece] = _things()
	var before: int = 0
	var real: int = int(_ground["seed"])
	for seed_v: int in [real, 1, 2, 3, 4]:
		var bare: Array[String] = _in_the_way(_land(_ctx(seed_v)), things, false)
		before += bare.size()
		if seed_v == real:
			gut.p("without the hold, in the game: %s" % [bare])
		var ctx: Dictionary = _ctx(seed_v)
		Night.hold_ground(ctx)
		assert_eq((ctx["free"] as Array).size(), (_numbers()["free"] as Array).size())
		var land: Array[AnvilOutskirtsField.Piece] = _land(ctx)
		assert_eq(_in_the_way(land, things, false), [] as Array[String], "seed %d" % seed_v)
		assert_gt(land.size(), 60, "and there is still land all round")
		if seed_v == real:
			gut.p("lines through it, in the game: %s" % [_in_the_way(land, things, true)])
			assert_eq(_in_the_way(land, _things(true), true), [] as Array[String], "no rail, main or road runs through a house")
	assert_gt(before, 0, "the hold is what keeps it free")


func test_the_free_ground_holds_everything_but_what_lies_at_the_base() -> void:
	var c: Dictionary = _numbers()
	for t: AnvilOutskirtsField.Piece in _things():
		var inside: bool = false
		for r: Dictionary in c["free"]:
			var q: Vector3 = Night._level(_ground["terrain"], _frame(), Night._v(r["at"]), float(r["yaw"])).affine_inverse() * t.xf.origin
			inside = inside or (absf(q.x) < float(r["size"][0]) * 0.5 and absf(q.z) < float(r["size"][1]) * 0.5)
		var from_base: float = (_ground["hubs"][SITE] as Vector3).angle_to(t.xf.origin) * (_ground["terrain"] as SphereTerrain).R
		assert_true(inside or from_base < 122.0, "%s, %.0f m from the base" % [t.piece, from_base])


func test_the_ball_run_finds_other_ground() -> void:
	var ctx: Dictionary = _ctx(int(_ground["seed"]))
	Night.hold_ground(ctx)
	var keep: YardKeepOut = ctx["keep_out"]
	var c: Dictionary = _numbers()
	for at: Array in [c["hut"]["at"], c["notice"], c["lines"]["line1"]["drum"], c["lines"]["line2"]["drum"], c["lines"]["line3"]["drum"],
			c["fuses"][0]["at"], c["fuses"][1]["at"], c["fuses"][2]["at"]]:
		assert_true(keep.blocks(Night._level(ctx["terrain"], _frame(), Night._v(at), 0.0).origin.normalized()), "held: %s" % [at])
	assert_false(keep.in_building(_foot("", Night._v(c["notice"]), 0.0, Vector2.ONE).xf.origin.normalized()), "Lumi walks there")
	var pad: Transform3D = (ctx["terrain"] as SphereTerrain).site_transform(_ground["pads"][SITE])
	var spot: Dictionary = BallRun.pick_ground(pad, ctx["terrain"], ctx["grid"], ctx["cells"], PackedVector3Array(), keep)
	assert_false(spot.is_empty(), "there is still a level place for it")
	if spot.is_empty():
		return
	var run := AnvilOutskirtsField.Piece.new()
	run.xf = spot["xf"]
	run.size = BallRun.Track.HALF * 2.0
	run.reach = run.size.length() * 0.5
	for t: AnvilOutskirtsField.Piece in _things():
		if t.xf.origin.distance_to(run.xf.origin) < t.reach + run.reach + 2.0:
			assert_gt(AnvilOutskirtsField.gap(run, t), 0.0, "the ball run and %s" % t.piece)


func test_a_world_without_that_base_is_left_alone() -> void:
	var none: Dictionary = {}
	Night.hold_ground(none)
	assert_false(none.has("free"))
	var small: Dictionary = {"terrain": _ground["terrain"], "hubs": [Vector3.UP, Vector3.DOWN]}
	Night.hold_ground(small)
	assert_false(small.has("free"))


# --- The card ------------------------------------------------------------------------------------------

func _chain() -> Array:
	return PlanetSteps.objectives([], "anvil")


func test_the_chapter_stands_between_the_thirty_hexes_and_the_next_base() -> void:
	var chain: Array = _chain()
	var ids: Array = chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	var at: int = ids.find("anvil_hex30")
	assert_eq(ids.slice(at + 1, at + 8), Array(STEPS))
	assert_eq(ids[at + 8], "hub_fly_5", "and the story goes on from there")
	for i: int in STEPS.size():
		var d: Dictionary = chain[at + 1 + i]
		assert_true(d.get("joined", false), "%s came later" % d["id"])
		assert_eq([d["part"], d["key"], int(d["target"])], [Night.PARTS[i][0], Night.PARTS[i][1], Night.PARTS[i][2]], "%s counts what the chapter counts" % d["id"])


func test_an_older_save_keeps_its_place() -> void:
	var was: Array = [PlanetCfg.current, GameState.flags, GameState.stats]
	PlanetCfg.current = "anvil"
	var chain: Array = _chain()
	var old: Array = chain.map(func(d: Dictionary) -> String: return str(d["id"])).filter(func(id: String) -> bool: return id not in STEPS)
	var sites: String = ",".join(HubPlan.entries("anvil").map(func(e: Dictionary) -> String: return str(int(e["site"]))))
	for pair: Array in [["anvil_disc", "anvil_disc"], ["anvil_hex30", "anvil_hex30"], ["hub_fly_5", "anvil_night_fuses"], ["anvil_hex60", "anvil_hex60"],
			["anvil_tower2", "anvil_tower2"], ["anvil_nine_wake", "anvil_nine_wake"], ["anvil_light_on", "anvil_light_on"]]:
		assert_has(old, pair[0])
		GameState.flags = {"route_ids": old.duplicate(), "route_sites": sites, "objective_step": old.find(pair[0]), "objectives_v2": true}
		GameState.stats = {"hubs_woken": 4, "hubs_seen": 4, "rocket_tier": 9}
		var o: Objectives = autofree(Objectives.new())
		o.chain = chain
		o.step = old.find(pair[0])
		o._follow_route()
		while o.step < chain.size() and (o._done_before(chain[o.step]) or PlanetSteps.is_hub_step(chain[o.step])):
			o.step += 1
		assert_eq(str(chain[o.step]["id"]), pair[1], "a save at %s" % pair[0])
	PlanetCfg.current = was[0]
	GameState.flags = was[1]
	GameState.stats = was[2]


func test_the_hook_holds_the_ground_before_it_plans_the_land() -> void:
	var ctx: Dictionary = _ctx(int(_ground["seed"]))
	var host: Node3D = add_child_autofree(Node3D.new())
	var land: AnvilOutskirtsField = Hooks.outskirts(host, ctx) as AnvilOutskirtsField
	assert_not_null(land)
	land.set_process(false)
	assert_eq(land._free.size(), (_numbers()["free"] as Array).size())
	assert_true((ctx["keep_out"] as YardKeepOut)._world_keys.has("night:first"))

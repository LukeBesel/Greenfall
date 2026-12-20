extends RefCounted
## O042 probe. A real SphereCrew on a level-5 grid with terrain, a FakeWorld
## (no depot node: haulers sell at drop_dir), near bodies stepped by hand like
## tests/test_g11_robots.gd. One robot sets off; at a seeded moment a building
## (one circle, or a short wall of circles) appears through crew.set_obstacles
## on its remaining route, over its destination, or on top of it. Measures:
##   outcome   reached the job / picked the bale / sold the load, and when;
##   inside_s  seconds the body overlapped a building circle (near bodies);
##   far_in_s  seconds a far record lay inside a circle (no body: invisible);
##   promote_in a far record promoted while inside a circle;
##   unstuck   stall recoveries; no_path idles;
##   value     bale value on the ground + on the forks + sold (trade multiplier
##             removed) before and after: must not change.

const HUB := 100
const DT_NEAR := 1.0 / 30.0
const DT_FAR := 0.25

var grid: SphereGrid
var crew: SphereCrew
var world: Node3D
var lumi: Node3D
var u: Dictionary
var kind := ""
var near := true
var rng := RandomNumberGenerator.new()
var t := 0.0
var build_t := -1.0
var circles: Array = []
var where := ""  # path | dest | on_bot
var outcome_t := -1.0
var inside_s := 0.0
var max_pen_m := 0.0
var far_in_s := 0.0
var promote_in := false
var promote_pen := 0.0
var promote_out_s := -1.0  # seconds a promoted body needed to leave the wall (-1: still inside after 20 s)
var no_path_s := 0.0
var value_before := 0.0
var target_cell := -1
var _sold_before := 0.0
var _bale_id := -1
var _carry_n := 0
var notes: Array[String] = []
var preset: Array = []  # control: these circles stand from the start
var first_in_t := -1.0
var dist_at_build := -1.0


class FakeWorld extends Node3D:
	var _cubes_root: Node3D
	var depot: Node3D = null

	func add_cube(c: JunkCube) -> void:
		_cubes_root.add_child(c)


static func new_grid() -> Array:
	var g := SphereGrid.new()
	g.generate(5)
	g.radius_m = SphereGrid.radius_for(5, 10.0)
	return [g, SphereTerrain.new(g, 7)]


func build(p_grid: SphereGrid, terrain: SphereTerrain, parent: Node, run_seed: int, p_kind: String, p_near: bool, p_where: String, fixed: bool = false) -> void:
	grid = p_grid
	kind = p_kind
	near = p_near
	where = p_where
	rng.seed = run_seed
	seed(run_seed)
	var cells := SphereCells.new(grid.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(1)
	cells.refresh_all()
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	world = FakeWorld.new()
	parent.add_child(world)
	(world as FakeWorld)._cubes_root = Node3D.new()
	world.add_child((world as FakeWorld)._cubes_root)
	crew = (load("res://systems/opus/o042/o042_crew.gd").new() if fixed else SphereCrew.new()) as SphereCrew
	world.add_child(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	crew.rings = 10
	crew.world = world
	crew.add_cube_fn = Callable(world, "add_cube")
	crew.set_process(false)
	if crew.bale_view:
		crew.bale_view.set_process(false)
	lumi = Node3D.new()
	world.add_child(lumi)
	# Near: Lumi stands at the hub. Far: on the other side of the globe.
	var at: Vector3 = grid.centers[HUB] if near else -grid.centers[HUB]
	lumi.global_position = surface.ground(at)
	crew.focus = lumi
	var ring := _ring(rng.randi_range(4, 8))
	target_cell = ring
	match kind:
		"cleaner":
			cells.junk[target_cell] = 1.0
			cells.state[target_cell] = 0
			cells.refresh_all()
			u = crew.spawn("scoopie", rng.randi_range(0, 3), HUB, HUB, "", "clean")
		"hauler":
			_bale(target_cell)
			u = crew.spawn("haulbug", rng.randi_range(0, 3), HUB, HUB)
		"loaded":
			u = crew.spawn("haulbug", rng.randi_range(0, 3), target_cell, HUB)
			for i: int in rng.randi_range(1, 3):
				(u["carry"] as Array).append(40.0 + 10.0 * i)
			target_cell = HUB
	_carry_n = (u["carry"] as Array).size()
	value_before = _value()
	_sold_before = crew.cashed


func _ring(r: int) -> int:
	var inner := {}
	for c: int in grid.cells_around(HUB, r - 1):
		inner[c] = true
	var shell: Array[int] = []
	for c: int in grid.cells_around(HUB, r):
		if not inner.has(c):
			shell.append(c)
	return shell[rng.randi_range(0, shell.size() - 1)]


func _bale(cell: int) -> void:
	crew._bale_seq += 1
	_bale_id = crew._bale_seq
	crew.bales.append({"id": crew._bale_seq, "cell": cell, "dir": grid.centers[cell], "value": 50.0, "units": 12.0, "claimed": "",
		"info": SphereBales.bale_info(12.0)})


func _value() -> float:
	var v := 0.0
	for b: Dictionary in crew.bales:
		v += float(b["value"])
	for x: Dictionary in crew.units:
		for c: Variant in x["carry"]:
			v += float(c)
	return v + (crew.cashed - _sold_before) / maxf(Hub.trade_mult(), 0.0001)


func _route_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var b: SphereBot = u["bot"]
	if b:
		pts.append(b.dir)
		if b.goal != Vector3.ZERO:
			pts.append(b.goal)
		pts.append_array(b.path)
	else:
		var r: Dictionary = u["rec"]
		pts.append(r["dir"])
		if r.get("goal", Vector3.ZERO) != Vector3.ZERO:
			pts.append(r["goal"])
		for p: Variant in r.get("path", []):
			pts.append(p)
	return pts


func _place() -> void:
	var s := crew.surface
	var here := crew.unit_dir(u)
	var center := Vector3.ZERO
	var along := Vector3.ZERO
	match where:
		"pre":
			# Control: the same kind of building already stands on the line before the robot plans.
			var dest2: Vector3 = crew.drop_dir(HUB) if kind == "loaded" else grid.centers[target_cell]
			center = here.slerp(dest2, rng.randf_range(0.25, 0.75)).normalized()
			along = (dest2 - here).normalized()
		"on_bot":
			center = here
			along = SphereMath.any_perpendicular(here)
		"dest":
			var dest: Vector3 = grid.centers[target_cell] if kind != "hauler" else crew.bales[0]["dir"] if not crew.bales.is_empty() else grid.centers[target_cell]
			if kind == "loaded":
				dest = crew.drop_dir(HUB)
			center = dest
			along = SphereMath.any_perpendicular(dest)
		_:
			var pts := _route_points()
			if pts.size() < 2:
				notes.append("no route to block")
				return
			var total := 0.0
			for i: int in range(1, pts.size()):
				total += pts[i - 1].angle_to(pts[i])
			var want := total * rng.randf_range(0.25, 0.75)
			for i: int in range(1, pts.size()):
				var seg := pts[i - 1].angle_to(pts[i])
				if want <= seg or i == pts.size() - 1:
					center = pts[i - 1].slerp(pts[i], clampf(want / maxf(seg, 1e-9), 0.0, 1.0)).normalized()
					along = (pts[i] - pts[i - 1]).normalized()
					break
				want -= seg
	var side := center.cross(along).normalized()
	center = SphereMath.advance(center, side, rng.randf_range(-2.0, 2.0) / s.radius)[0]
	var n := 1 if rng.randf() < 0.5 else rng.randi_range(2, 4)  # a machine or a short wall
	var r := rng.randf_range(1.0, 3.5)
	for i: int in n:
		var off := (float(i) - float(n - 1) * 0.5) * r * 1.6
		circles.append([SphereMath.advance(center, side, off / s.radius)[0], r])
	crew.set_obstacles("o042", circles)
	build_t = t
	if crew.swarm and circles.size() > 0:
		crew._obs_t = INF  # as on the next tick


func _inside() -> float:
	var d := crew.unit_dir(u)
	var b: SphereBot = u["bot"]
	var body := b.body_radius if b else 0.0
	var worst := 0.0
	for c: Array in circles:
		var pen := float(c[1]) + body - d.angle_to(c[0]) * crew.surface.radius
		worst = maxf(worst, pen)
	return worst


func _done() -> bool:
	match kind:
		"cleaner":
			return int(u["job"]) == target_cell and str(u["mode"]) == "work" or not crew.cells.is_dirty(target_cell)
		"hauler":
			return crew.bales.is_empty()
		"loaded":
			return (u["carry"] as Array).is_empty()
	return false


func run(limit_s: float, build_after_s: float) -> void:
	if where == "pre":
		_place()
	elif not preset.is_empty():
		circles = preset
		crew.set_obstacles("o042", circles)
		build_t = 0.0
	while t < limit_s:
		var dt := DT_NEAR if near else DT_FAR
		for x: Dictionary in crew.units:
			if x["bot"] != null:
				(x["bot"] as SphereBot).set_process(false)
				(x["bot"] as SphereBot).step(dt)
		crew.tick(dt)
		t += dt
		if build_t < 0.0 and t >= build_after_s and where != "pre" and preset.is_empty():
			_place()
			if not circles.is_empty():
				dist_at_build = crew.unit_dir(u).angle_to(circles[0][0]) * crew.surface.radius
		if build_t >= 0.0:
			var pen := _inside()
			if pen > 0.05:
				if u["bot"] != null:
					if first_in_t < 0.0:
						first_in_t = t
					inside_s += dt
					max_pen_m = maxf(max_pen_m, pen)
				else:
					far_in_s += dt
		if str(u.get("idle", "")) == "no path":
			no_path_s += dt
		if outcome_t < 0.0 and _done():
			outcome_t = t
			if near or kind != "loaded":
				break
	if not near and build_t >= 0.0:
		# Lumi walks up to the robot: does it get a body inside a wall?
		lumi.global_position = crew.surface.ground(crew.unit_dir(u))
		crew.tick(DT_FAR)
		if u["bot"] != null and _inside() > 0.05:
			promote_in = true
			promote_pen = _inside()
			# Does the new body get out by itself? Step it near for 20 s.
			for i: int in 600:
				for x: Dictionary in crew.units:
					if x["bot"] != null:
						(x["bot"] as SphereBot).step(DT_NEAR)
				crew.tick(DT_NEAR)
				if _inside() <= 0.05:
					promote_out_s = float(i + 1) * DT_NEAR
					break


func row() -> Dictionary:
	var lost := value_before - _value()
	return {"kind": kind, "near": near, "where": where, "circles": circles.size(),
		"r": float(circles[0][1]) if not circles.is_empty() else 0.0, "build_t": build_t,
		"done_t": outcome_t, "first_in_t": first_in_t, "dist_at_build": dist_at_build, "inside_s": inside_s, "max_pen": max_pen_m, "far_in_s": far_in_s, "promote_in": promote_in, "promote_pen": promote_pen, "promote_out_s": promote_out_s,
		"unstuck": float(u["log"]["unstuck"]), "no_path_s": no_path_s, "lost_value": lost,
		"mode": str(u["mode"]), "idle": str(u.get("idle", "")), "notes": notes}

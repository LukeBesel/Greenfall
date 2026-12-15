extends RefCounted
## [F039] Spatial queries under clustered buildings at every Verdance base, checked against
## brute force, and the crew's route time on the same ground.
##
## Buildings are random boxes (3 to 24 m, any yaw, three clusters within 90 m of each base) turned
## into obstacle discs by the game's own SphereObstacles._circles_of. Checked:
##   near     SphereSwarm.obstacles_near (bucket index past 48 discs) against a linear scan
##   blocked  SphereObstacles.blocked_cells (SphereGrid.cells_within per disc) against every
##            hex within 180 m of the base tested against every disc
##   route    SphereCrew.route against Dijkstra over the same passable hexes: a strict route
##            must be a shortest one; a route through blocked hexes (the crew's fallback) is
##            only allowed when no strict route exists

const Fixture := preload("res://systems/fable/f036/bank_fixture.gd")

var fx: Fixture
var rng := RandomNumberGenerator.new()


func _init(p_fx: Fixture, seed_value: int) -> void:
	fx = p_fx
	rng.seed = seed_value


func buildings(hub: int, count: int) -> Array:
	var grid := fx.globe.grid
	var surface := fx.globe.surface
	var frame := BellfordRiver.frame(grid.centers[hub], grid.radius_m)
	var cores: Array[Vector2] = []
	for i: int in 3:
		cores.append(Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(15.0, 70.0))
	var out: Array = []
	for i: int in count:
		var at: Vector2 = cores[rng.randi() % 3] + Vector2(rng.randfn(0.0, 9.0), rng.randfn(0.0, 9.0))
		var up := BellfordRiver.to_dir(frame, at)
		var fwd := SphereMath.tangent_dir(Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU), up, SphereMath.any_perpendicular(up))
		var size := Vector3(rng.randf_range(3.0, 24.0), rng.randf_range(2.0, 9.0), rng.randf_range(3.0, 12.0))
		var xf := Transform3D(SphereMath.basis_from_up_fwd(up, fwd), up * grid.radius_m)
		out.append_array(SphereObstacles._circles_of(xf, AABB(-size * 0.5, size), surface))
	return out


## Mismatches of the bucketed lookup against a linear scan, over `n` queries round `hub`.
func near_mismatches(swarm: SphereSwarm, hub: int, n: int) -> int:
	var grid := fx.globe.grid
	var frame := BellfordRiver.frame(grid.centers[hub], grid.radius_m)
	var bad := 0
	for i: int in n:
		var d := BellfordRiver.to_dir(frame, Vector2(rng.randf_range(-140.0, 140.0), rng.randf_range(-140.0, 140.0)))
		if i % 5 == 0 and not swarm.obstacles.is_empty():
			# On a disc, and one bucket width away from it: the index's edges.
			var o: Array = swarm.obstacles[rng.randi() % swarm.obstacles.size()]
			d = (o[0] as Vector3) if i % 10 == 0 else BellfordRiver.to_dir(BellfordRiver.frame(o[0], grid.radius_m), Vector2(SphereSwarm.OBS_BUCKET_M, 0.0))
		var radius: float = [2.5, 6.0, 12.0, 40.0][i % 4]
		var lim := radius / grid.radius_m
		var want: Array = []
		for o: Array in swarm.obstacles:
			if d.angle_to(o[0]) < lim + float(o[1]) / grid.radius_m:
				want.append(o)
		if swarm.obstacles_near(d, radius) != want:
			bad += 1
	return bad


## Hexes where blocked_cells and brute force disagree, for one base's discs and one margin.
func blocked_mismatches(hub: int, discs: Array, margin: float) -> int:
	var grid := fx.globe.grid
	var got := {}
	for c: int in SphereObstacles.blocked_cells(grid, discs, margin):
		got[c] = true
	var bad := 0
	for c: int in grid.cells_within(grid.centers[hub], 180.0):
		var want := false
		for o: Array in discs:
			var r := float(o[1]) - margin
			if r > 0.0 and grid.centers[c].angle_to(o[0]) * grid.radius_m <= r:
				want = true
				break
		if want != got.has(c):
			bad += 1
		got.erase(c)
	return bad + got.size()  # anything blocked beyond 180 m of the base is wrong too


## Shortest strict distance (radians) between two hexes by Dijkstra, INF when there is none
## within `reach_m` of `from`.
func shortest(crew: SphereCrew, from: int, to: int, reach_m: float) -> float:
	var grid := fx.globe.grid
	var cells := fx.globe.cells
	var best := {from: 0.0}
	var keys := PackedFloat64Array([0.0])
	var ids := PackedInt32Array([from])
	var done := {}
	while not ids.is_empty():
		var c := ids[0]
		var g := keys[0]
		ids.remove_at(0)
		keys.remove_at(0)
		if done.has(c):
			continue
		done[c] = true
		if c == to:
			return g
		for nb: int in grid.neighbors(c):
			if done.has(nb) or grid.distance_m(nb, from) > reach_m:
				continue
			if nb != to and (cells.state[nb] == 5 or crew.blocked.has(nb)):
				continue
			var ng := g + grid.centers[c].angle_to(grid.centers[nb])
			if ng < float(best.get(nb, INF)):
				best[nb] = ng
				var at := keys.bsearch(ng)
				keys.insert(at, ng)
				ids.insert(at, nb)
	return INF


## Routes round one base: {pairs, strict, loose, none, wrong (strict but not shortest), gave_up
## (loose or none although a strict route exists), worst_ms, total_ms}.
func routes(crew: SphereCrew, hub: int, pairs: int) -> Dictionary:
	var grid := fx.globe.grid
	var cells := fx.globe.cells
	var open: Array[int] = []
	for c: int in grid.cells_within(grid.centers[hub], 200.0):
		if cells.state[c] != 5 and not crew.blocked.has(c):
			open.append(c)
	var out := {"pairs": 0, "strict": 0, "loose": 0, "none": 0, "wrong": 0, "gave_up": 0, "worst_ms": 0.0, "total_ms": 0.0, "examples": []}
	if open.size() < 2:
		return out
	for i: int in pairs:
		var a := open[rng.randi() % open.size()]
		var b := open[rng.randi() % open.size()]
		if a == b or (crew.crossing != null and crew.crossing.crosses(a, b)):
			continue
		out.pairs += 1
		var t := Time.get_ticks_usec()
		var p := crew.route(a, b, "haul")
		var ms := float(Time.get_ticks_usec() - t) / 1000.0
		out.worst_ms = maxf(out.worst_ms, ms)
		out.total_ms += ms
		var ref := shortest(crew, a, b, 700.0)
		var through := false
		var length := 0.0
		for k: int in p.size():
			through = through or (k > 0 and k < p.size() - 1 and crew.blocked.has(p[k]))
			if k > 0:
				length += grid.centers[p[k - 1]].angle_to(grid.centers[p[k]])
		if p.is_empty():
			out.none += 1
		elif through:
			out.loose += 1
		else:
			out.strict += 1
			if ref < INF and length > ref + 1e-6:
				out.wrong += 1
				(out.examples as Array).append("hub %d %d -> %d: %.1f m, shortest %.1f m" % [hub, a, b, length * grid.radius_m, ref * grid.radius_m])
		if (p.is_empty() or through) and ref < INF:
			out.gave_up += 1
			(out.examples as Array).append("hub %d %d -> %d: %s, strict route of %.1f m exists" % [hub, a, b, "no route" if p.is_empty() else "through blocked hexes", ref * grid.radius_m])
	return out

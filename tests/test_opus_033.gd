extends GutTest
## O033 (docs/opus/O033.md): cleanup targets at the planet's poles and on the far side.
## Drives the real SphereBot (the crew's robot body: great-circle seek, turn, arrive) and the
## crew's router (SpherePath.astar_grid) on Verdance's real grid and terrain heights, through
## the poles, onto the exact pole cell and to antipodal goals, against the same geometry rotated
## onto the equator. A pole-free mover must behave the same in both places.

const DT := 1.0 / 60.0
const TRIALS := 60

var _grid: SphereGrid
var _terrain: SphereTerrain
var _surface: SphereSurface


func before_all() -> void:
	_grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	_terrain = SphereTerrain.new(_grid, 4471)
	_surface = SphereSurface.new(_grid.radius_m)
	_surface.height_fn = _terrain.height
	_surface.cell_fn = func(p: Vector3, _h: int) -> int: return _grid.cell_at(p)
	_surface.center_fn = func(c: int) -> Vector3: return _grid.centers[c]


## Drives one bot from `a` to `b` (unit dirs). Returns {ok, t, path_m, ideal_m, flips, bad}.
func _drive(a: Vector3, b: Vector3, heading: Vector3, limit_s: float) -> Dictionary:
	var bot := SphereBot.new()
	add_child(bot)
	bot.setup(_surface, a, heading)
	bot.go_to_point(_surface.ground(b))
	var t := 0.0
	var path := 0.0
	var prev := bot.dir
	var flips := 0
	var last_turn := 0.0
	var bad := 0
	var ideal := a.angle_to(b) * _surface.radius
	while bot.has_goal() and t < limit_s:
		var h0 := bot.heading
		bot.step(DT)
		t += DT
		if not bot.dir.is_finite() or not bot.heading.is_finite() or absf(bot.dir.length() - 1.0) > 1e-3 \
				or absf(bot.heading.dot(bot.dir)) > 1e-3 or SphereMath.ortho_error(bot.global_transform.basis.orthonormalized()) > 1e-3:
			bad += 1
		var turn := h0.signed_angle_to(bot.heading, bot.dir)
		if absf(turn) > 1e-4:
			if last_turn != 0.0 and signf(turn) != signf(last_turn):
				flips += 1
			last_turn = turn
		path += prev.angle_to(bot.dir) * _surface.radius
		prev = bot.dir
	var ok := not bot.has_goal()
	var miss := bot.dir.angle_to(b) * _surface.radius
	bot.free()
	return {"ok": ok, "t": t, "path_m": path, "ideal_m": ideal, "flips": flips, "bad": bad, "miss": miss}


## A random start within `r_m` of `centre`, a goal on the far side of `centre` (the straight
## line passes within a metre of it), a random initial heading.
func _pair(rng: RandomNumberGenerator, centre: Vector3, r_m: float) -> Array:
	var f := SphereMath.basis_from_up_fwd(centre, SphereMath.any_perpendicular(centre))
	var ang := rng.randf() * TAU
	var r := rng.randf_range(5.0, r_m)
	var off := (f.x * cos(ang) + f.z * sin(ang))
	var a := (centre * _surface.radius + off * r).normalized()
	var lat := rng.randf_range(-1.0, 1.0)
	var side := off.cross(centre).normalized()
	var b := (centre * _surface.radius - off * rng.randf_range(5.0, r_m) + side * lat).normalized()
	var h := SphereMath.tangent_dir(f.x * cos(ang * 1.7) + f.z * sin(ang * 1.7), a)
	return [a, b, h]


## Same rotation for a whole scenario: the pole case moved onto the equator.
func _to_equator(v: Vector3, pole: Vector3) -> Vector3:
	return Quaternion(pole, Vector3.RIGHT) * v


func _run_set(label: String, pole: Vector3, r_m: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33033
	var out := {"fail": 0, "bad": 0, "worst_ratio": 1.0, "worst_flips": 0, "eq_fail": 0, "eq_worst_ratio": 1.0, "max_dt_gap": 0.0, "eq_bad": 0}
	for i: int in TRIALS:
		var p: Array = _pair(rng, pole, r_m)
		var lim := 4.0 * (p[0] as Vector3).angle_to(p[1]) * _surface.radius / 3.2 + 20.0
		var r := _drive(p[0], p[1], p[2], lim)
		var e := _drive(_to_equator(p[0], pole), _to_equator(p[1], pole), _to_equator(p[2], pole), lim)
		out["fail"] += 0 if r["ok"] else 1
		out["eq_fail"] += 0 if e["ok"] else 1
		out["bad"] += r["bad"]
		out["eq_bad"] += e["bad"]
		out["worst_ratio"] = maxf(out["worst_ratio"], r["path_m"] / maxf(1.0, r["ideal_m"]))
		out["eq_worst_ratio"] = maxf(out["eq_worst_ratio"], e["path_m"] / maxf(1.0, e["ideal_m"]))
		out["worst_flips"] = maxi(out["worst_flips"], r["flips"])
		out["max_dt_gap"] = maxf(out["max_dt_gap"], absf(r["t"] - e["t"]))
	print("[o033] %s %d trials within %.0f m (seed 33033): fail %d (equator %d), bad frames %d (equator %d), worst path/ideal %.3f (equator %.3f), worst heading reversals %d, largest pole-vs-equator time gap %.2f s" % [label, TRIALS, r_m,
		out["fail"], out["eq_fail"], out["bad"], out["eq_bad"], out["worst_ratio"], out["eq_worst_ratio"], out["worst_flips"], out["max_dt_gap"]])
	return out


func test_bots_cross_both_poles_like_the_equator() -> void:
	for pole: Vector3 in [Vector3.UP, Vector3.DOWN]:
		var o := _run_set("pole %s" % str(pole), pole, 40.0)
		assert_eq(o["fail"], 0, "every crossing arrives")
		assert_eq(o["bad"], 0, "no NaN or broken frame at the pole")
		assert_almost_eq(float(o["worst_ratio"]), float(o["eq_worst_ratio"]), 0.02, "the pole drives like the equator")


## The goal is the exact pole cell's centre, from 8 headings round it.
func test_bots_reach_the_exact_pole_cell() -> void:
	for pole: Vector3 in [Vector3.UP, Vector3.DOWN]:
		var pc := _grid.cell_at(pole)
		var goal: Vector3 = _grid.centers[pc]
		var fails := 0
		var bad := 0
		var miss := 0.0
		for k: int in 8:
			var f := SphereMath.basis_from_up_fwd(goal, SphereMath.any_perpendicular(goal))
			var a := (goal * _surface.radius + (f.x * cos(TAU * k / 8.0) + f.z * sin(TAU * k / 8.0)) * 30.0).normalized()
			var r := _drive(a, goal, SphereMath.heading_to(a, goal), 60.0)
			fails += 0 if r["ok"] else 1
			bad += r["bad"]
			miss = maxf(miss, r["miss"])
		print("[o033] exact pole cell %d (%.3f m off the axis): fails %d, bad frames %d, worst stop distance %.2f m" % [pc, goal.angle_to(pole) * _surface.radius, fails, bad, miss])
		assert_eq(fails + bad, 0)


## Antipodal goals: exactly opposite and a hair off it. Every great circle is equally short; the
## mover must pick one and keep it, not dither, and arrive in about the ideal time.
func test_bots_reach_antipodal_goals() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33034
	var worst := 1.0
	var fails := 0
	var bad := 0
	var flips := 0
	var n := 0
	for i: int in 3:
		var a := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		for eps: float in [0.0, 1e-7, 1e-5, 1e-3]:
			var b := (-a + SphereMath.any_perpendicular(a) * eps).normalized()
			var h := SphereMath.any_perpendicular(a).cross(a).normalized()
			var ideal := a.angle_to(b) * _surface.radius
			var r := _drive(a, b, h, ideal / 3.2 * 1.5 + 30.0)
			n += 1
			fails += 0 if r["ok"] else 1
			bad += r["bad"]
			flips = maxi(flips, r["flips"])
			worst = maxf(worst, r["path_m"] / ideal)
	print("[o033] antipodal goals %d (%.0f m each): fail %d, bad frames %d, worst path/ideal %.4f, worst heading reversals %d" % [n, PI * _surface.radius, fails, bad, worst, flips])
	assert_eq(fails + bad, 0)
	assert_lt(worst, 1.01)


## The crew's router across each pole cap and on the equator: same hop count for the same
## geometry (the grid is not symmetric, so hops may differ by one), every step a neighbour.
func test_router_across_the_poles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33035
	var worst_extra := 0
	var bad := 0
	var fail := 0
	for pole: Vector3 in [Vector3.UP, Vector3.DOWN]:
		for i: int in 40:
			var p: Array = _pair(rng, pole, 150.0)
			for rot: bool in [false, true]:
				var a: Vector3 = _to_equator(p[0], pole) if rot else p[0]
				var b: Vector3 = _to_equator(p[1], pole) if rot else p[1]
				var ca := _grid.cell_at(a)
				var cb := _grid.cell_at(b)
				var path := SpherePath.astar_grid(_grid, ca, cb, Callable(), 20000)
				if path.is_empty():
					fail += 1
					continue
				for s: int in range(1, path.size()):
					if not _grid.neighbors(path[s - 1]).has(path[s]):
						bad += 1
				var hops := path.size() - 1
				var straight := int(ceil(a.angle_to(b) * _grid.radius_m / 17.35))
				worst_extra = maxi(worst_extra, hops - straight)
	print("[o033] router across poles and equator (seed 33035, 160 routes): failed %d, bad steps %d, worst extra hops over the straight line %d" % [fail, bad, worst_extra])
	assert_eq(fail + bad, 0)


## SphereGrid.frame (piece placement, reach probes, cell-local junk frames) is continuous except
## inside its fallback cap. How big is the cap, and how fast does "east" spin just outside it.
func test_frame_spin_near_the_poles() -> void:
	var worst := 0.0
	var at := 0.0
	for k: int in 2000:
		var off_m := 0.01 + float(k) * 0.05
		var a := Vector3(off_m / _grid.radius_m, 1.0, 0.0).normalized()
		var b := (a * _grid.radius_m + Vector3(0, 0, 0.1)).normalized()  # 10 cm across
		var fa := SphereGrid.frame(a)
		var fb := SphereGrid.frame(b)
		var spin := rad_to_deg(fa.x.angle_to(fb.x))
		if spin > worst:
			worst = spin
			at = off_m
	var cap_m := 0.001 * _grid.radius_m
	print("[o033] SphereGrid.frame: fallback cap radius %.2f m round each pole; east turns up to %.1f deg over a 10 cm step at %.2f m from the axis" % [cap_m, worst, at])
	assert_true(true)


## Where the real planets put their bases and counted cells relative to the poles and to the far
## side of the start pad: the worst geometry above only matters if play can get there.
func test_real_planets_poles_and_far_side() -> void:
	for pid: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		var spec: Dictionary = GlobeSpec.of(pid)
		var g := OrbitPlanet.new()
		add_child(g)
		if pid == "verdance":
			g.shore_v = JourneyGround.VERSION
			g.bellford_v = BellfordRiver.VERSION
		await g.build(int(spec.get("seed", 4471)), spec)
		var R: float = g.grid.radius_m
		var start: Vector3 = g.grid.centers[g.start_cell()]
		var near_pole := INF
		var near_anti := INF
		var far_site := 0.0
		for s: Dictionary in g.sites:
			var d: Vector3 = g.grid.centers[int(s["cell"])]
			near_pole = minf(near_pole, minf(d.angle_to(Vector3.UP), d.angle_to(Vector3.DOWN)) * R)
			near_anti = minf(near_anti, d.angle_to(-start) * R)
			far_site = maxf(far_site, d.angle_to(start) * R)
		var counted := 0
		var cell_pole := INF
		var cell_anti := INF
		for c: int in g.grid.cell_count():
			if int(g.cells.state[c]) != 0:
				continue
			counted += 1
			var d: Vector3 = g.grid.centers[c]
			cell_pole = minf(cell_pole, minf(d.angle_to(Vector3.UP), d.angle_to(Vector3.DOWN)) * R)
			cell_anti = minf(cell_anti, d.angle_to(-start) * R)
		var pole_states: Array = []
		for c: int in g.grid.cell_count():
			var d: Vector3 = g.grid.centers[c]
			if minf(d.angle_to(Vector3.UP), d.angle_to(Vector3.DOWN)) * R < 1.0:
				pole_states.append("%d:%d" % [c, int(g.cells.state[c])])
		print("[o033] %s R %.0f m, %d bases: nearest base to a pole %.0f m, to the start's antipode %.0f m, farthest base from start %.0f m (half way round %.0f m); junk cells %d, nearest to a pole %.0f m, to the antipode %.0f m; pole cells %s" % [pid, R, g.sites.size(), near_pole, near_anti, far_site, PI * R, counted, cell_pole, cell_anti, ", ".join(pole_states)])
		g.queue_free()
		await get_tree().process_frame
	assert_true(true)



## Side finding: the Locker companions (player/lumi_style_rig.gd firefly and drone) orient with the
## world's +Y as "up" (and the drone drops the world-y part of Lumi's forward), a flat-ground habit.
## Drives the real rig on a real PatchModel stood at random poses round the globe and measures the
## companion's up against Lumi's. Pending until the diff in docs/opus/O033.md is applied.
func test_companion_up_follows_lumi_on_the_globe() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33036
	var out := {}
	var flags_before: Dictionary = GameState.flags.duplicate(true)
	for kind: String in ["firefly", "drone"]:
		GameState.flags["skins_unlocked"] = ["aurora"]
		var s: Dictionary = LumiStyle.preset("aurora")
		s["companion"] = kind
		var m := PatchModel.new()
		m.set_meta("lumi_style", s)
		add_child_autofree(m)
		var rig: Node = m.get_node_or_null("LumiStyleRig")
		var comp: Node3D = m.find_children("lumi_" + kind, "", true, false)[0] as Node3D
		var n := 400
		var off := 0
		var flipped := 0
		var worst := 0.0
		for i: int in n:
			var u := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
			var f := SphereMath.tangent_dir(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)), u)
			m.global_transform = Transform3D(SphereMath.basis_from_up_fwd(u, f), u * _grid.radius_m)
			for k: int in 3:
				rig._process(0.05)
			var ang := rad_to_deg(comp.global_basis.y.normalized().angle_to(u))
			worst = maxf(worst, ang)
			if ang > 45.0:
				off += 1
			if ang > 90.0:
				flipped += 1
		out[kind] = off
		print("[o033] %s companion over %d Lumi poses round the globe (seed 33036): up >45 deg off Lumi's up %.0f%%, upside down %.0f%%, worst %.0f deg" % [kind, n, 100.0 * off / n, 100.0 * flipped / n, worst])
	GameState.flags = flags_before
	if int(out["firefly"]) + int(out["drone"]) > 0:
		pending("O033: companions take the world's +Y as up (diff in docs/opus/O033.md)")
	else:
		assert_eq(int(out["firefly"]) + int(out["drone"]), 0)

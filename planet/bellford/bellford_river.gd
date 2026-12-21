class_name BellfordRiver
extends RefCounted
## Bellford's river, the Wend (data/bellford.json, docs/BELLFORD.md). Lucas, 8 Dec: the start city
## is a real town split by a river, with a bridge to clean and unlock to reach the other side.
## The river is cut into the survey (PlanetData) before the terrain is built: a band of water hexes
## past the pad town, running parallel to the way the nearest lake lies (so one end flows into it),
## straight round the bridge and gently bending further out. Lumi cannot walk on water
## (Patch.shore_clamp), so the far bank is reached over the bridge once it is repaired.
## Everything here is a pure function of the survey and the config: a load carves the same river
## (the save's cell states are applied after it), and the geometry dictionary it returns is what the
## runtime (Bellford) uses for the banks and the bridge.
## Site metres: x east, z south round the start pad (SphereGrid.frame of the pad's cell), distances
## along the ground (the exponential map), as the town and its outskirts use.

const VERSION: int = 1
const PATH: String = "res://data/bellford.json"

static var _cfg: Dictionary = {}
## The live globe's river geometry ({} when this globe has none): set by OrbitPlanet before the
## sites build, read by the outskirts (the east bank's town) and the hinterland (kept off it).
static var live: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_cfg = d
	return _cfg


static func rcfg() -> Dictionary:
	return cfg().get("river", {})


static func applies(planet_id: String) -> bool:
	return (cfg().get("planets", ["verdance"]) as Array).has(planet_id)


# --- Frame ------------------------------------------------------------------------------------------

## The frame round the pad: {"c0", "e", "s", "R"}.
static func frame(c0: Vector3, radius_m: float) -> Dictionary:
	var b: Basis = SphereGrid.frame(c0)
	return {"c0": c0.normalized(), "e": b.x, "s": b.z, "R": radius_m}


## Site metres -> a direction on the sphere.
static func to_dir(g: Dictionary, p: Vector2) -> Vector3:
	var c0: Vector3 = g["c0"]
	var v: Vector3 = (g["e"] as Vector3) * p.x + (g["s"] as Vector3) * p.y
	var d: float = v.length()
	if d < 0.0001:
		return c0
	var a: float = d / float(g["R"])
	return (c0 * cos(a) + v / d * sin(a)).normalized()


## A direction (or a world point) -> site metres.
static func to_site(g: Dictionary, dir: Vector3) -> Vector2:
	var c0: Vector3 = g["c0"]
	var u: Vector3 = dir.normalized()
	var v: Vector3 = u - c0 * u.dot(c0)
	var l: float = v.length()
	if l < 0.000001:
		return Vector2.ZERO
	var a: float = atan2(l, u.dot(c0)) * float(g["R"])
	var t: Vector3 = v / l * a
	return Vector2(t.dot(g["e"]), t.dot(g["s"]))


# --- The river's line --------------------------------------------------------------------------------

## The river's middle, as the across-coordinate n at along-coordinate t.
static func mid_n(g: Dictionary, t: float) -> float:
	var straight: float = float(g.get("straight", 90.0))
	var bend: float = smoothstep(straight * 0.5, straight * 1.8, absf(t))
	return float(g["D"]) + float(g["A"]) * sin(TAU * t / maxf(1.0, float(g["L"]))) * bend


## Signed distance across the river from its middle (negative: the pad's side, the west bank).
static func side_of(g: Dictionary, p: Vector2) -> float:
	var t: float = p.dot(g["T"])
	var n: float = p.dot(g["N"])
	return n - mid_n(g, t)


## Whether a site point lies on the pad's bank (west). The east bank is across the bridge.
static func west(g: Dictionary, p: Vector2) -> bool:
	return side_of(g, p) < 0.0


## A point on the river's middle.
static func mid_point(g: Dictionary, t: float) -> Vector2:
	return (g["T"] as Vector2) * t + (g["N"] as Vector2) * mid_n(g, t)


# --- The east bank's town --------------------------------------------------------------------------

## The middle of the east bank's own town (site metres): across the bridge, east_core_m past the river.
static func east_core(g: Dictionary) -> Vector2:
	var ec: Dictionary = cfg().get("east_town", {})
	return (g["N"] as Vector2) * (float(g["D"]) + float(ec.get("core_m", 150.0)))


## Whether a site point is in the east bank's town (its core and its houses): the outskirts build
## it, the hinterland keeps off it.
static func in_east_town(g: Dictionary, p: Vector2) -> bool:
	if g.is_empty():
		return false
	var ec: Dictionary = cfg().get("east_town", {})
	return side_of(g, p) > float(g["hw"]) and p.distance_to(east_core(g)) < float(ec.get("houses_r_m", 230.0))


# --- Carving ----------------------------------------------------------------------------------------

## Cuts the river into the survey. home: the start pad's cell; sea: the survey's sea level;
## other_hubs: cells of the other bases (the river stops short of them). Returns the geometry
## ({} when nothing was cut), with "cells" = how many hexes became river.
## [merge] The cells the last carve turned to water, with the state each had before (the second
## base's shore pick reads the land as it was, then keeps off the river: JourneyGround.second_pick).
static var carved: Dictionary = {}


static func carve(p: PlanetData, home: int, sea: float, other_hubs: Array = [], side: float = 0.0) -> Dictionary:
	carved = {}
	var rc: Dictionary = rcfg()
	var gr: GeoSphere = p.grid
	var R: float = p.radius_m
	var g: Dictionary = frame(gr.centers[home], R)
	var hw: float = float(rc.get("half_w_m", 15.0))
	g["D"] = float(rc.get("offset_m", 205.0))
	g["A"] = float(rc.get("wiggle_m", 40.0))
	g["L"] = float(rc.get("wiggle_len_m", 520.0))
	g["straight"] = float(rc.get("straight_m", 90.0))
	g["hw"] = hw
	# Which way the lake lies: the water hexes 260..1100 m out, summed over a 60 degree window.
	var T: Vector2 = _lake_way(p, home, g)
	g["T"] = T
	# Of the two sides, the one whose line crosses less water (a new cut through land, not a lake).
	var best_n := Vector2(-T.y, T.x)
	var best_wet: int = 1 << 30
	var best_s: float = 1.0
	# [merge] side 1 / -1 forces a side (the walk to the second base must not cross the river).
	for sgn: float in ([side] if side != 0.0 else [1.0, -1.0]):
		var gg: Dictionary = g.duplicate()
		gg["N"] = Vector2(-T.y, T.x) * sgn
		var wet: int = 0
		var hint: int = home
		for k: int in range(-60, 61):
			var c: int = gr.nearest_from(to_dir(gg, mid_point(gg, float(k) * 10.0)), hint)
			hint = c
			if p.state[c] == PlanetData.State.WATER:
				wet += 1
		if wet < best_wet:
			best_wet = wet
			best_n = gg["N"]
			best_s = sgn
	g["N"] = best_n
	g["side"] = best_s
	var others: Array[Vector3] = []
	for h: Variant in other_hubs:
		if int(h) >= 0 and int(h) != home:
			others.append(gr.centers[int(h)])
	var gap_a: float = float(rc.get("hub_gap_m", 260.0)) / R
	var lake_from: float = maxf(220.0, float(g["D"]))
	var water: Dictionary = {}
	var ends: Array[float] = [0.0, 0.0]
	for way: int in 2:  # 0: downstream (+t, toward the lake), 1: upstream (-t)
		var sgn_t: float = 1.0 if way == 0 else -1.0
		var reach: float = float(rc.get("down_m" if way == 0 else "up_m", 1200.0))
		var hint: int = home
		var t: float = 0.0
		while t <= reach:
			var mp: Vector2 = mid_point(g, t * sgn_t)
			var cd: Vector3 = to_dir(g, mp)
			var cc: int = gr.nearest_from(cd, hint)
			hint = cc
			var stop: bool = false
			for o: Vector3 in others:
				if cd.angle_to(o) < gap_a:
					stop = true
					break
			# Flowed into standing water (not our own cut): the river ends there.
			if not stop and t > lake_from and p.state[cc] == PlanetData.State.WATER and not water.has(cc):
				stop = true
			if stop:
				break
			var k: float = -hw
			while k <= hw + 0.01:
				var c: int = gr.nearest_from(to_dir(g, mp + (g["N"] as Vector2) * k), hint)
				if not water.has(c):
					water[c] = true
				k += 3.0
			ends[way] = t
			t += 4.0
	g["t0"] = -ends[1]
	g["t1"] = ends[0]
	var drop: float = float(rc.get("drop", 0.08))
	var junk_v: float = clampf(float(rc.get("junk", 0.65)), 0.0, 1.0)
	var made: int = 0
	for c: int in water:
		if p.state[c] == PlanetData.State.WATER:
			continue
		carved[c] = p.state[c]
		p.state[c] = PlanetData.State.WATER
		p.elevation[c] = minf(p.elevation[c], sea - drop)
		p.junk[c] = junk_v
		made += 1
	# The banks: coast where the river borders them.
	var coast: int = PlanetData.BIOMES.find("neon_coast")
	if coast >= 0:
		for c: int in water:
			for j: int in gr.neighbors(c):
				if p.state[j] != PlanetData.State.WATER and p.city[j] < 0:
					p.biome[j] = coast
	p.recount()
	g["cells"] = made
	g["bridge"] = _bridge_span(p, g, home)
	return g


## Unit 2D direction (site metres) toward the most lake water round home.
static func _lake_way(p: PlanetData, home: int, g: Dictionary) -> Vector2:
	var gr: GeoSphere = p.grid
	var R: float = p.radius_m
	var c0: Vector3 = g["c0"]
	var bins := PackedFloat32Array()
	bins.resize(36)
	var rings: int = int(ceil(1100.0 / 8.6))
	for c: int in p.cells_within(home, rings):
		if p.state[c] != PlanetData.State.WATER:
			continue
		var d: float = gr.centers[c].angle_to(c0) * R
		if d < 260.0 or d > 1100.0:
			continue
		var sp: Vector2 = to_site(g, gr.centers[c])
		bins[int(floor((atan2(sp.y, sp.x) + PI) / TAU * 36.0)) % 36] += 1.0
	var best: float = -1.0
	var best_a: float = 0.0
	for k: int in 36:
		var sum: float = 0.0
		for j: int in range(-3, 4):
			sum += bins[(k + j + 36) % 36]
		if sum > best:
			best = sum
			best_a = (float(k) + 0.5) / 36.0 * TAU - PI
	return Vector2(cos(best_a), sin(best_a))


## The bridge's span across the river at t = 0, in n (site metres across): the first and last water
## along the line, plus land_m onto each bank.
static func _bridge_span(p: PlanetData, g: Dictionary, home: int) -> Dictionary:
	var land: float = float((cfg().get("bridge", {}) as Dictionary).get("land_m", 7.0))
	var D: float = float(g["D"])
	var hw: float = float(g["hw"])
	var first: float = INF
	var last: float = -INF
	var hint: int = p.grid.nearest_from(to_dir(g, (g["N"] as Vector2) * D), home)
	var n: float = D - hw - 30.0
	while n <= D + hw + 30.0:
		var c: int = p.grid.nearest_from(to_dir(g, (g["N"] as Vector2) * n), hint)
		hint = c
		if p.state[c] == PlanetData.State.WATER:
			first = minf(first, n)
			last = maxf(last, n)
		n += 0.5
	if first == INF:
		first = D - hw
		last = D + hw
	return {"a": first - land, "b": last + land, "water_a": first, "water_b": last}

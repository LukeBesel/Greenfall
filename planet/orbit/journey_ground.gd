class_name JourneyGround
extends RefCounted
## The ground of the journey's first stretch on Verdance (data/journey.json):
## - The start town stands on dry land. The survey's sea level used to put a lake right through
##   the start town (a lake hex 19 m from the pad, 74 lake hexes within 120 m); the land round the
##   pad is lifted just above the water, and the old lake falls away again past `dry_m`, so its
##   shore can still be seen from the edge of town.
## - The second base (the plan's order-2 hub) stands on the shore of a big water body, the nearest
##   such spot at walking distance from home, with the water beyond the town as Lumi walks in.
## New games only: OrbitPlanet.shore_v is VERSION for a fresh globe and the save's own value
## (0 before this) on a load, so a saved world never changes under the player.

const VERSION: int = 1
const PATH: String = "res://data/journey.json"
const LIFT: float = 0.03  # survey elevation above the sea the dried ground gets (x14 m: about 0.4 m)

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_cfg = d
	return _cfg


static func applies(planet_id: String) -> bool:
	return (cfg().get("planets", ["verdance"]) as Array).has(planet_id)


## Lifts the lake out of the start town. Returns how many water hexes became land.
## sea: the survey's sea level (PlanetData.generate's percentile).
static func dry_home(p: PlanetData, home: int, sea: float) -> int:
	var h: Dictionary = cfg().get("home", {})
	var dry_m: float = float(h.get("dry_m", 235.0))
	var ramp_m: float = maxf(1.0, float(h.get("ramp_m", 45.0)))
	var c0: Vector3 = p.grid.centers[home]
	var rings: int = int(ceil((dry_m + ramp_m) / 17.0)) + 2
	var city_cells: Dictionary = {}
	var home_city: int = p.city[home]
	if home_city >= 0:
		var cd: Dictionary = p.cities[home_city]
		for c: int in p.cells_within(int(cd["cell"]), int(cd["rings"])):
			city_cells[c] = true
	var changed: Array[int] = []
	var near: Array[int] = p.cells_within(home, rings)
	for c: int in near:
		var d: float = p.grid.centers[c].angle_to(c0) * p.radius_m
		if d > dry_m + ramp_m:
			continue
		var target: float = sea + LIFT
		if d > dry_m:
			target = sea + LIFT - 2.0 * LIFT * (d - dry_m) / ramp_m
		if p.elevation[c] >= target:
			continue
		p.elevation[c] = target
		if target >= sea and p.state[c] == PlanetData.State.WATER:
			p.state[c] = PlanetData.State.JUNK
			p.junk[c] = 1.0
			if city_cells.has(c):
				p.city[c] = home_city
			changed.append(c)
	# Biomes: the town's own where it reaches, coast only where water still borders it.
	var coast: int = PlanetData.BIOMES.find("neon_coast")
	var rust: int = PlanetData.BIOMES.find("rustlands")
	var town_b: int = PlanetData.BIOMES.find("old_capital") if home_city >= 0 and bool(p.cities[home_city].get("capital", false)) else PlanetData.BIOMES.find("sprawl")
	for c: int in near:
		if p.state[c] == PlanetData.State.WATER:
			continue
		var wet: bool = false
		for j: int in p.grid.neighbors(c):
			if p.state[j] == PlanetData.State.WATER:
				wet = true
				break
		if p.city[c] >= 0 and p.city[c] == home_city:
			p.biome[c] = town_b
		elif wet:
			p.biome[c] = coast
		elif p.biome[c] == coast or changed.has(c):
			p.biome[c] = rust
	p.recount()
	return changed.size()


## The cell for the second base: on a big water body's shore, at walking distance from home.
## picks: the hub cells so far (picks[0] is home); skip: the index being replaced. -1 = none fits.
static func second_pick(p: PlanetData, picks: Array[int], skip: int) -> int:
	var s: Dictionary = cfg().get("second", {})
	var rng_home: Array = s.get("from_home_m", [1000.0, 1900.0])
	var shore: Array = s.get("shore_m", [175.0, 235.0])
	var min_body: int = int(s.get("min_body_cells", 8000))
	var away: float = deg_to_rad(float(s.get("away_deg", 100.0)))
	var gap_m: float = float(s.get("min_hub_gap_m", 900.0))
	var g: GeoSphere = p.grid
	var R: float = p.radius_m
	var home: int = picks[0]
	var hd: Vector3 = g.centers[home]
	var reach: float = (float(rng_home[1]) + float(shore[1]) + 60.0) / R
	var n: int = p.cell_count()
	# Water bodies (flood fill over the whole planet, from the water near home).
	var body := PackedInt32Array()
	body.resize(n)
	body.fill(-1)
	var sizes: Array[int] = []
	for c: int in n:
		if p.state[c] != PlanetData.State.WATER or body[c] >= 0 or g.centers[c].angle_to(hd) > reach:
			continue
		var id: int = sizes.size()
		var count: int = 0
		var q: Array[int] = [c]
		body[c] = id
		while not q.is_empty():
			var k: int = q.pop_back()
			count += 1
			for j: int in g.neighbors(k):
				if body[j] < 0 and p.state[j] == PlanetData.State.WATER:
					body[j] = id
					q.append(j)
		sizes.append(count)
	# Nearest water and nearest big water per land cell (multi-source BFS, carrying the source).
	var any_src := _near_water(p, body, sizes, 0, hd, reach, float(shore[1]))
	var big_src := _near_water(p, body, sizes, min_body, hd, reach, float(shore[1]))
	var cands: Array = []  # [score, cell]
	for c: int in n:
		if big_src[c] < 0 or p.state[c] == PlanetData.State.WATER:
			continue
		var dc: Vector3 = g.centers[c]
		var dh: float = dc.angle_to(hd) * R
		if dh < float(rng_home[0]) or dh > float(rng_home[1]):
			continue
		var w_big: float = dc.angle_to(g.centers[big_src[c]]) * R
		var w_any: float = dc.angle_to(g.centers[any_src[c]]) * R if any_src[c] >= 0 else INF
		if w_big < float(shore[0]) or w_big > float(shore[1]) or w_any < float(shore[0]):
			continue
		# The water lies beyond the town, seen from the way in.
		var to_home: Vector3 = (hd - dc * dc.dot(hd)).normalized()
		var to_sea: Vector3 = (g.centers[big_src[c]] - dc * dc.dot(g.centers[big_src[c]])).normalized()
		if to_home.angle_to(to_sea) < away:
			continue
		var ok: bool = true
		for i: int in picks.size():
			if i != skip and i != 0 and dc.angle_to(g.centers[picks[i]]) * R < gap_m:
				ok = false
				break
		if ok:
			# Score: the walk, plus a strong pull to the water's edge (a base that only sees the
			# sea far off is not on the coast).
			cands.append([dh + float(s.get("shore_weight", 4.0)) * (w_big - float(shore[0])), c])
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# The first whose straight line from home stays on land: the card's beam points straight at
	# it, so following the beam must never walk Lumi into a lake.
	for e: Array in cands:
		if dry_line(p, home, int(e[1])):
			return int(e[1])
	return -1


## Whether the great-circle line from cell a to cell b crosses no water (a sample every 8 m).
static func dry_line(p: PlanetData, a: int, b: int) -> bool:
	var g: GeoSphere = p.grid
	var da: Vector3 = g.centers[a]
	var db: Vector3 = g.centers[b]
	var steps: int = maxi(2, int(da.angle_to(db) * p.radius_m / 8.0))
	var c: int = a
	for k: int in steps + 1:
		c = g.nearest_from(da.slerp(db, float(k) / steps), c)
		if p.state[c] == PlanetData.State.WATER:
			return false
	return true


static func _near_water(p: PlanetData, body: PackedInt32Array, sizes: Array[int], min_body: int, hd: Vector3, reach: float, max_m: float) -> PackedInt32Array:
	var g: GeoSphere = p.grid
	var n: int = p.cell_count()
	var src := PackedInt32Array()
	src.resize(n)
	src.fill(-1)
	var q: Array[int] = []
	for c: int in n:
		if body[c] >= 0 and sizes[body[c]] >= min_body:
			src[c] = c
			q.append(c)
	var max_a: float = (max_m + 20.0) / p.radius_m
	var head: int = 0
	while head < q.size():
		var k: int = q[head]
		head += 1
		var s0: int = src[k]
		for j: int in g.neighbors(k):
			if src[j] >= 0:
				continue
			if g.centers[j].angle_to(g.centers[s0]) > max_a or g.centers[j].angle_to(hd) > reach:
				continue
			src[j] = s0
			q.append(j)
	return src

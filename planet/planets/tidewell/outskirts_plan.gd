extends RefCounted
## [tw-sea] What stands between Tidewell's bases, decided per hex from the planet seed (pure data:
## no nodes, no meshes; planet/planets/tidewell/outskirts_field.gd draws it, the GUT test reads it).
##
##   routes   every base is joined to its nearest bases along the short arc. Over water the arc is a
##            buoyed channel (buoys on alternating sides, now and then a pile marker); over land it
##            is a paved causeway track with way posts. Nothing else stands on a route.
##   water    shore hexes: piers out from the bank, moored boats, mangroves, a wreck aground, net
##            floats. A one-hex strait between two islands: a plank causeway on piles. Shallows:
##            boats, floats, half-sunk boats, mooring piles. Open sea: a small rig now and then,
##            floats, a sunk boat, a lone buoy.
##   land     shore hexes: stilt shacks and boat sheds facing the water, drying racks, mangroves, a
##            beached boat. Inland: hamlets (shacks, racks, sheds) and salt works (pans) where
##            low-frequency noise puts them, denser past a base's edge and beside a route.
##
##   big      sea stacks in twos and threes, an arch, a beacon, a silt line and skerries out on the
##            water, clear of the channels and the story's boat lanes; one mark (mill, daymark, net
##            loft, hull house, tower, lookout) or a ship's ribs per stretch of land.
##   small    boulders, driftwood, sand fence, crab pots, marram beside the rest.
##
## Land or water is read per hex from SphereCells (state 5 = water), never assumed, so the same
## rules hold for a lake world and for a sea with islands. Nothing is decided on a hub site, in
## the junk keep-out, or within hub_clear_m of a base (home_clear_m of the home base).
## An item is [kind, Transform3D (world, planet at the origin), footprint Vector2 (x, z),
## variant, collider height (0 = walk-through), flags].

const PATH: String = "res://planet/planets/tidewell/outskirts.json"
const WATER: int = 5

enum {K_TRACK, K_POST, K_BUOY, K_DOLPHIN, K_SHACK, K_SHED, K_RACK, K_SALTPAN, K_MANGROVE, K_BOAT, K_WORKBOAT, K_PIER, K_CAUSEWAY, K_RIG, K_WRECK, K_FLOATS,
	K_STACK, K_SKERRY, K_SEAMARK, K_PONTOON, K_MARK, K_ROCKS, K_RIBS, K_DRIFT, K_FENCE, K_POTS, K_MARRAM, K_COUNT}
const NAMES: PackedStringArray = ["track", "post", "buoy", "dolphin", "shack", "shed", "rack", "saltpan", "mangrove", "boat", "workboat", "pier", "causeway", "rig", "wreck", "floats",
	"stack", "skerry", "seamark", "pontoon", "mark", "rocks", "ribs", "drift", "fence", "pots", "marram"]
## Footprint x, collider height, footprint z per kind (a 0 height is walk-through).
const SIZE: Array[Vector3] = [
	Vector3(2.6, 0.0, 6.0), Vector3(0.5, 2.6, 0.5), Vector3(1.6, 0.0, 1.6), Vector3(1.3, 3.2, 1.3),
	Vector3(4.6, 4.4, 4.0), Vector3(5.6, 3.8, 7.6), Vector3(4.2, 2.1, 1.1), Vector3(9.0, 0.0, 7.0),
	Vector3(3.0, 3.0, 3.0), Vector3(2.0, 1.1, 5.2), Vector3(3.4, 3.0, 9.2), Vector3(2.4, 0.9, 11.0),
	Vector3(3.0, 0.9, 16.0), Vector3(8.0, 9.0, 8.0), Vector3(5.0, 3.6, 16.0), Vector3(1.0, 0.0, 12.0),
	Vector3(9.4, 14.0, 9.4), Vector3(7.2, 1.6, 7.2), Vector3(6.0, 12.0, 6.0), Vector3(2.6, 1.1, 15.0),
	Vector3(7.4, 6.0, 6.8), Vector3(4.4, 1.6, 4.4), Vector3(4.2, 1.6, 11.4), Vector3(1.6, 0.0, 4.4), Vector3(0.8, 0.0, 8.0), Vector3(4.4, 0.9, 1.6), Vector3(4.0, 0.0, 4.0),
]
## Where a kind may stand: 0 land only, 1 water only, 2 either.
const WHERE: PackedInt32Array = [0, 0, 1, 1, 0, 0, 0, 0, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0]
## Looks per kind (the field builds one mesh per look and state).
const VARIANTS: PackedInt32Array = [1, 1, 1, 2, 5, 1, 2, 1, 2, 3, 2, 1, 1, 1, 1, 1, 6, 3, 2, 1, 6, 4, 2, 3, 2, 2, 3]
## Stack 3 is an arch: a leg on either side of its hex's middle, this far out along its X, and free
## water between them (outskirts_rocks.gd _arch).
const ARCH: int = 3
const ARCH_LEG_M: float = 9.0
const F_WRECKED: int = 1  # stays a ruin whatever is cleaned round it (sunk boats, the wreck)
const F_ROUTE: int = 2    # a route marker: wins every gap contest

var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var keep_out: YardKeepOut
var hubs: Array[Vector3] = []
var seed_value: int = 4471
var cfg: Dictionary = {}
## [a, b, normal of the arc's plane, tangent at a toward b, middle, cos of half the span, length m]
var routes: Array = []

## The straight way between one base of the story and the next, [normal, middle, cos of half the
## span]: boats sail there, so no rock stands on it.
var lanes: Array = []

var _zone := FastNoiseLite.new()
var _salt := FastNoiseLite.new()
var _angle := FastNoiseLite.new()
var _cand: Dictionary = {}
var _decided: Dictionary = {}
var _R: float = 1.0
var _hub_clear: float = 175.0
var _home_clear: float = 225.0


static func load_cfg() -> Dictionary:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	return v if v is Dictionary else {}


func setup(p_grid: SphereGrid, p_terrain: SphereTerrain, p_cells: SphereCells, p_hubs: Array, p_seed: int, p_keep_out: YardKeepOut = null, p_cfg: Dictionary = {}) -> void:
	grid = p_grid
	terrain = p_terrain
	cells = p_cells
	keep_out = p_keep_out
	seed_value = p_seed
	cfg = p_cfg if not p_cfg.is_empty() else load_cfg()
	hubs.clear()
	for h: Variant in p_hubs:
		hubs.append((h as Vector3).normalized())
	_R = terrain.R
	_hub_clear = float(cfg.get("hub_clear_m", 175.0))
	_home_clear = float(cfg.get("home_clear_m", 225.0))
	var z: Dictionary = cfg.get("zones", {})
	_zone.seed = seed_value + 3301
	_zone.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_zone.frequency = 1.0 / float(z.get("hamlet_m", 260.0))
	_salt.seed = seed_value + 3302
	_salt.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_salt.frequency = 1.0 / float(z.get("salt_m", 340.0))
	_angle.seed = seed_value + 3303
	_angle.frequency = 1.0 / 500.0
	_build_routes()
	lanes.clear()
	for i: int in mini(int(_rc("sea", "lane_bases", 9.0)), hubs.size()) - 1:
		var n: Vector3 = hubs[i].cross(hubs[i + 1])
		if n.length_squared() > 1e-10:
			lanes.append([n.normalized(), (hubs[i] + hubs[i + 1]).normalized(), cos(hubs[i].angle_to(hubs[i + 1]) * 0.5)])


# --- Small helpers -------------------------------------------------------------------------

func is_water(c: int) -> bool:
	return cells.state[c] == WATER


func h01(c: int, salt: int) -> float:
	return float(hash([seed_value, c, salt]) & 0xFFFFFF) / float(0xFFFFFF)


func _rc(group: String, key: String, fallback: float) -> float:
	return float((cfg.get(group, {}) as Dictionary).get(key, fallback))


## Metres from a direction to the nearest base's edge of clear ground (negative inside it).
func hub_edge_m(dir: Vector3) -> float:
	var best: float = INF
	for i: int in hubs.size():
		best = minf(best, hubs[i].angle_to(dir) * _R - (_home_clear if i == 0 else _hub_clear))
	return best


## Nothing may stand at this direction: a base, its clear ground, or the junk keep-out.
func clear_at(dir: Vector3) -> bool:
	if hub_edge_m(dir) < 0.0:
		return false
	if not terrain.site_at(dir).is_empty():
		return false
	return keep_out == null or not keep_out.blocks(dir)


func blocked(c: int) -> bool:
	if cells.flags[c] & (SphereCells.F_SITE | SphereCells.F_HUB):
		return true
	return not clear_at(grid.centers[c])


## Sea level at a direction (planet/sites/sphere_water.gd draws the surface this far under the
## ground's own height) and the ground.
func sea_h(dir: Vector3) -> float:
	return terrain.height(dir) - SphereWater.BELOW_LAND


func _shift(d: Vector3, tangent: Vector3, metres: float) -> Vector3:
	return (d + tangent * (metres / _R)).normalized()


func _tangent(d: Vector3, v: Vector3) -> Vector3:
	var t: Vector3 = v - d * v.dot(d)
	return t.normalized() if t.length_squared() > 1e-12 else SphereGrid.frame(d).z


func _yawed(d: Vector3, yaw: float) -> Vector3:
	return SphereGrid.frame(d).z.rotated(d, yaw)


## A frame standing at direction d, h metres above R, its +Z looking along fwd, then tilted.
func _place(d: Vector3, fwd: Vector3, h: float, tilt: Basis = Basis.IDENTITY) -> Transform3D:
	var z: Vector3 = _tangent(d, fwd)
	var x: Vector3 = d.cross(z).normalized()
	return Transform3D(Basis(x, d, z) * tilt, d * (_R + h))


func _item(kind: int, xf: Transform3D, variant: int = 0, flags: int = 0) -> Array:
	var s: Vector3 = SIZE[kind]
	return [kind, xf, Vector2(s.x, s.z), variant, s.y, flags]


func _pick(table: Variant, roll: float, dens: float) -> String:
	if not table is Dictionary:
		return ""
	var acc: float = 0.0
	for k: String in table:
		acc += float(table[k]) * dens
		if roll < acc:
			return k
	return ""


## Whether hex c out-rolls every hex within `rings` of it (rare big things never cluster).
func _local_max(c: int, rings: int, salt: int) -> bool:
	var v: float = h01(c, salt)
	for o: int in grid.cells_around(c, rings):
		if o != c and h01(o, salt) >= v:
			return false
	return true


## Lowest and highest ground under a footprint (corners and middle).
func _span(d: Vector3, fwd: Vector3, size: Vector2) -> Vector2:
	var z: Vector3 = _tangent(d, fwd)
	var x: Vector3 = d.cross(z).normalized()
	var lo: float = INF
	var hi: float = -INF
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
		var q: Vector3 = (d + (x * s.x * size.x * 0.5 + z * s.y * size.y * 0.5) / _R).normalized()
		var hgt: float = terrain.height(q)
		lo = minf(lo, hgt)
		hi = maxf(hi, hgt)
	return Vector2(lo, hi)


# --- Routes --------------------------------------------------------------------------------

func _build_routes() -> void:
	routes.clear()
	var links: int = int(_rc("routes", "links", 2.0))
	var seen: Dictionary = {}
	for i: int in hubs.size():
		var order: Array = []
		for j: int in hubs.size():
			if j != i:
				order.append([hubs[i].angle_to(hubs[j]), j])
		order.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]))
		for k: int in mini(links, order.size()):
			var j: int = order[k][1]
			var key := Vector2i(mini(i, j), maxi(i, j))
			if seen.has(key):
				continue
			seen[key] = true
			var a: Vector3 = hubs[key.x]
			var b: Vector3 = hubs[key.y]
			if a.cross(b).length_squared() < 1e-10:
				continue
			var n: Vector3 = a.cross(b).normalized()
			var ang: float = a.angle_to(b)
			routes.append([a, b, n, n.cross(a).normalized(), (a + b).normalized(), cos(ang * 0.5), ang * _R])


func _route_point(r: Array, s_m: float) -> Vector3:
	var t: float = s_m / _R
	return ((r[0] as Vector3) * cos(t) + (r[3] as Vector3) * sin(t)).normalized()


## Metres from a direction to the nearest route's centre line (INF when none is near).
func route_m(dir: Vector3) -> float:
	var best: float = INF
	for r: Array in routes:
		var lat: float = absf(dir.dot(r[2])) * _R
		if lat < best and dir.dot(r[4]) >= float(r[5]):
			best = lat
	return best


## Metres from a direction to the nearest of the story's boat lanes or buoyed channels.
func lane_m(dir: Vector3) -> float:
	var best: float = route_m(dir)
	for l: Array in lanes:
		if dir.dot(l[1]) >= float(l[2]):
			best = minf(best, absf(dir.dot(l[0])) * _R)
	return best


func _nearest_route(dir: Vector3) -> Array:
	var best: float = INF
	var out: Array = []
	for r: Array in routes:
		var lat: float = absf(dir.dot(r[2])) * _R
		if lat < best and dir.dot(r[4]) >= float(r[5]):
			best = lat
			out = r
	return out


## The route pieces that belong to hex c: track strips (land) and markers (buoys, pile markers,
## way posts), each owned by the hex its own spot lies in.
func _route_items(c: int, out: Array) -> void:
	var dir: Vector3 = grid.centers[c]
	var rc: Dictionary = cfg.get("routes", {})
	var piece: float = float(rc.get("piece_m", 6.0))
	var marker: float = float(rc.get("marker_m", 48.0))
	var post_m: float = float(rc.get("post_m", 60.0))
	var half: float = float(rc.get("channel_half_m", 7.0))
	var post_side: float = float(rc.get("post_side_m", 2.6))
	var tw: float = float(rc.get("track_w", 2.6))
	var every: int = maxi(1, int(rc.get("dolphin_every", 4.0)))
	var reach: float = 14.0 + half
	for ri: int in routes.size():
		var r: Array = routes[ri]
		var n: Vector3 = r[2]
		if absf(dir.dot(n)) * _R > reach or dir.dot(r[4]) < float(r[5]) - reach / _R:
			continue
		var len_m: float = r[6]
		var s_c: float = atan2(dir.dot(r[3]), dir.dot(r[0])) * _R
		if is_water(c):
			for j: int in range(int(floor((s_c - reach) / marker)), int(ceil((s_c + reach) / marker)) + 1):
				var s: float = j * marker
				if s <= 0.0 or s >= len_m:
					continue
				var pc: Vector3 = _route_point(r, s)
				if not is_water(grid.cell_at_from(pc, c)):
					continue
				var side: float = 1.0 if j % 2 == 0 else -1.0
				var pos: Vector3 = _shift(pc, n, side * half)
				if not is_water(grid.cell_at_from(pos, c)):
					pos = pc
				if grid.cell_at_from(pos, c) != c or not clear_at(pos):
					continue
				var along: Vector3 = _route_point(r, s + 3.0) - pc
				if j % every == 0:
					out.append(_item(K_DOLPHIN, _place(pos, along, sea_h(pos)), 0 if side > 0.0 else 1, F_ROUTE))
				else:
					out.append(_item(K_BUOY, _place(pos, _yawed(pos, h01(c, 40 + j % 7) * TAU), sea_h(pos)), 0, F_ROUTE))
			continue
		for i: int in range(int(floor((s_c - reach) / piece)), int(ceil((s_c + reach) / piece)) + 1):
			var s: float = i * piece
			if s <= 0.0 or s >= len_m:
				continue
			var pm: Vector3 = _route_point(r, s)
			if grid.cell_at_from(pm, c) != c or not clear_at(pm):
				continue
			var p0: Vector3 = _route_point(r, s - piece * 0.5 - 0.1)
			var p1: Vector3 = _route_point(r, s + piece * 0.5 + 0.1)
			if is_water(grid.cell_at_from(p0, c)) or is_water(grid.cell_at_from(p1, c)):
				continue
			var g0: Vector3 = terrain.ground(p0)
			var g1: Vector3 = terrain.ground(p1)
			var z: Vector3 = g1 - g0
			var zl: float = z.length()
			z /= zl
			var x: Vector3 = terrain.ground(_shift(pm, n, tw * 0.5)) - terrain.ground(_shift(pm, n, -tw * 0.5))
			x = (x - z * x.dot(z)).normalized()
			var y: Vector3 = z.cross(x)
			if y.dot(pm) < 0.0:
				x = -x
				y = -y
			out.append([K_TRACK, Transform3D(Basis(x, y, z * zl), g0 + pm * 0.06), Vector2(tw, zl), 0, 0.0, F_ROUTE])
		for k: int in range(int(floor((s_c - reach) / post_m)), int(ceil((s_c + reach) / post_m)) + 1):
			var s2: float = (k + 0.5) * post_m
			if s2 <= 0.0 or s2 >= len_m:
				continue
			var pc2: Vector3 = _route_point(r, s2)
			var pos2: Vector3 = _shift(pc2, n, (1.0 if k % 2 == 0 else -1.0) * (tw * 0.5 + post_side))
			if grid.cell_at_from(pos2, c) != c or is_water(grid.cell_at_from(pc2, c)) or not clear_at(pos2):
				continue
			out.append(_item(K_POST, _place(pos2, _route_point(r, s2 + 3.0) - pc2, terrain.height(pos2) - 0.05), 0, F_ROUTE))


# --- A hex's own choice --------------------------------------------------------------------

func _candidate(c: int) -> Array:
	var v: Variant = _cand.get(c)
	if v == null:
		# A piece set off from its hex's middle may not end up on a base's clear ground.
		v = _decide_alone(c).filter(func(e: Array) -> bool: return clear_at((e[1] as Transform3D).origin.normalized()))
		_cand[c] = v
	return v


func _decide_alone(c: int) -> Array:
	var out: Array = []
	if blocked(c):
		return out
	_route_items(c, out)
	var dir: Vector3 = grid.centers[c]
	var rm: float = route_m(dir)
	if rm < _rc("routes", "clear_m", 13.0):
		return out  # a route hex: the channel or the track, nothing else
	var water: bool = is_water(c)
	if water and _rocks_at_sea(c, dir, out):
		return out
	if not water and _mark_on_land(c, dir, out):
		return out
	var n_other: int = 0
	var other := Vector3.ZERO
	var nb: PackedInt32Array = grid.neighbors(c)
	for o: int in nb:
		if is_water(o) != water:
			n_other += 1
			other += grid.centers[o]
	var z: Dictionary = cfg.get("zones", {})
	var dens: float = 1.0
	dens += clampf(1.0 - hub_edge_m(dir) / float(z.get("near_hub_m", 380.0)), 0.0, 1.0) * float(z.get("near_hub_bonus", 1.0))
	var near_route: bool = rm < float(z.get("near_route_m", 48.0))
	if near_route:
		dens += float(z.get("near_route_bonus", 0.8))
	var roll: float = h01(c, 1)
	if water:
		_decide_water(c, dir, nb, n_other, other, roll, dens, out)
	else:
		_decide_land(c, dir, n_other, other, roll, dens, near_route, out)
		_extras(c, dir, n_other, other, out)
	return out


func _decide_water(c: int, dir: Vector3, nb: PackedInt32Array, n_land: int, land_sum: Vector3, roll: float, dens: float, out: Array) -> void:
	var wt: Dictionary = cfg.get("water", {})
	var sea: float = sea_h(dir)
	var yaw_f: Vector3 = _yawed(dir, h01(c, 2) * TAU)
	var off: Vector3 = _shift(dir, _yawed(dir, h01(c, 3) * TAU), h01(c, 4) * 2.5)
	if n_land >= 2 and nb.size() == 6:
		# A strait: land on opposite sides of this one hex of water.
		for j: int in 3:
			var a: int = nb[j]
			var b: int = nb[j + 3]
			if is_water(a) or is_water(b) or blocked(a) or blocked(b):
				continue
			if _pick(wt.get("strait"), roll, 1.0) == "causeway":
				var ea: Vector3 = (dir + grid.centers[a]).normalized()
				var eb: Vector3 = (dir + grid.centers[b]).normalized()
				var xf: Transform3D = _place(dir, eb - ea, sea)
				var it: Array = _item(K_CAUSEWAY, xf)
				it[2] = Vector2(SIZE[K_CAUSEWAY].x, minf(SIZE[K_CAUSEWAY].z, ea.angle_to(eb) * _R + 1.0))
				out.append(it)
			return
	var what: String = ""
	if n_land > 0:
		what = _pick(wt.get("shore"), roll, dens)
	else:
		var shallow: bool = false
		for o: int in grid.cells_around(c, 2):
			if not is_water(o):
				shallow = true
				break
		what = _pick(wt.get("shallow" if shallow else "open"), roll, dens if shallow else 1.0)
	match what:
		"pier":
			var lands: Array[int] = []
			for o: int in nb:
				if not is_water(o) and not blocked(o):
					lands.append(o)
			if lands.is_empty():
				return
			var l: int = lands[int(h01(c, 5) * lands.size()) % lands.size()]
			var edge: Vector3 = (dir + grid.centers[l]).normalized()
			var out_v: Vector3 = _tangent(edge, dir - grid.centers[l])
			var reach: float = edge.angle_to(dir) * _R
			var len_m: float = minf(SIZE[K_PIER].z, reach * 1.25)
			var mid: Vector3 = _shift(edge, out_v, len_m * 0.5 - 0.8)
			var it: Array = _item(K_PIER, _place(mid, out_v, sea_h(mid)))
			it[2] = Vector2(SIZE[K_PIER].x, len_m)
			out.append(it)
		"boat":
			if n_land == 0 and h01(c, 6) < 0.35 and _local_max(c, 1, 7):
				out.append(_item(K_WORKBOAT, _place(off, yaw_f, sea_h(off) - 0.1, Basis(Vector3.FORWARD, (h01(c, 8) - 0.5) * 0.05)), int(h01(c, 9) * 2.0) % 2))
			else:
				out.append(_item(K_BOAT, _place(off, yaw_f, sea_h(off) - 0.08, Basis(Vector3.FORWARD, (h01(c, 8) - 0.5) * 0.08)), int(h01(c, 9) * 3.0) % 3))
		"sunk":
			var tilt: Basis = Basis(Vector3.FORWARD, (0.45 + 0.3 * h01(c, 8)) * (1.0 if h01(c, 10) < 0.5 else -1.0)) * Basis(Vector3.RIGHT, (h01(c, 11) - 0.3) * 0.3)
			if h01(c, 6) < 0.3 and _local_max(c, 1, 7):
				out.append(_item(K_WORKBOAT, _place(off, yaw_f, sea_h(off) - 0.75, tilt), int(h01(c, 9) * 2.0) % 2, F_WRECKED))
			else:
				out.append(_item(K_BOAT, _place(off, yaw_f, sea_h(off) - 0.3, tilt), int(h01(c, 9) * 3.0) % 3, F_WRECKED))
		"mangrove":
			var toward: Vector3 = _tangent(dir, land_sum / maxf(float(n_land), 1.0) - dir)
			var at: Vector3 = _shift(dir, toward, 3.5)
			if is_water(grid.cell_at_from(at, c)):
				out.append(_item(K_MANGROVE, _place(at, yaw_f, sea_h(at) - 0.1), int(h01(c, 9) * 2.0) % 2))
		"wreck":
			if _local_max(c, 2, 12):
				var tw: Basis = Basis(Vector3.FORWARD, 0.2 + 0.16 * h01(c, 8)) * Basis(Vector3.RIGHT, -0.05)
				out.append(_item(K_WRECK, _place(dir, yaw_f, sea - 0.55, tw), 0, F_WRECKED))
		"rig":
			if _local_max(c, 3, 13):
				out.append(_item(K_RIG, _place(dir, _yawed(dir, floorf(h01(c, 2) * 4.0) * PI * 0.5 + 0.2), sea)))
		"floats":
			out.append(_item(K_FLOATS, _place(off, yaw_f, sea_h(off))))
		"dolphin":
			out.append(_item(K_DOLPHIN, _place(off, yaw_f, sea_h(off)), int(h01(c, 9) * 2.0) % 2))
		"buoy":
			out.append(_item(K_BUOY, _place(off, yaw_f, sea_h(off))))


func _decide_land(c: int, dir: Vector3, n_water: int, water_sum: Vector3, roll: float, dens: float, near_route: bool, out: Array) -> void:
	var lt: Dictionary = cfg.get("land", {})
	var z: Dictionary = cfg.get("zones", {})
	var p: Vector3 = dir * _R
	var shore: bool = n_water > 0
	var seaward: Vector3 = _tangent(dir, water_sum / maxf(float(n_water), 1.0) - dir) if shore else Vector3.ZERO
	var group: String = "open"
	if shore:
		group = "shore"
	elif _salt.get_noise_3dv(p) > float(z.get("salt_at", 0.34)):
		group = "salt"
	elif _zone.get_noise_3dv(p) > float(z.get("hamlet_at", 0.12)) or (near_route and h01(c, 20) < 0.5):
		group = "hamlet"
	var what: String = _pick(lt.get(group), roll, dens)
	if what == "":
		return
	var yaw: float = _angle.get_noise_3dv(p) * PI + (h01(c, 2) - 0.5) * 0.5 + (PI * 0.5 if h01(c, 21) < 0.5 else 0.0)
	var fwd: Vector3 = _yawed(dir, yaw)
	if shore:
		fwd = seaward.rotated(dir, (h01(c, 2) - 0.5) * 0.4)
	elif near_route:
		var r: Array = _nearest_route(dir)
		if not r.is_empty():  # the front looks at the track
			var n: Vector3 = r[2]
			fwd = _tangent(dir, -n * signf(dir.dot(n))).rotated(dir, (h01(c, 2) - 0.5) * 0.3)
	var at: Vector3 = _shift(dir, _yawed(dir, h01(c, 3) * TAU), h01(c, 4) * 2.0)
	if shore and what in ["shack", "shed", "mangrove", "boat"]:
		at = _shift(dir, seaward, 2.0 + 2.0 * h01(c, 4))
		if is_water(grid.cell_at_from(at, c)):
			at = dir
	var max_slope: float = float(cfg.get("max_slope_m", 1.6))
	match what:
		"shack", "shed":
			var kind: int = K_SHACK if what == "shack" else K_SHED
			var size := Vector2(SIZE[kind].x, SIZE[kind].z)
			var sp: Vector2 = _span(at, fwd, size)
			if sp.y - sp.x > max_slope:
				return
			var xf: Transform3D = _place(at, fwd, sp.y)
			out.append(_item(kind, xf, int(h01(c, 9) * VARIANTS[kind]) % VARIANTS[kind]))
			if kind == K_SHACK and not shore and h01(c, 22) < 0.3:
				# A rack in the yard, clear of the walls so a robot passes between.
				var side: float = 1.0 if h01(c, 23) < 0.5 else -1.0
				var rd: Vector3 = _shift(at, xf.basis.x, side * (size.x * 0.5 + 3.2))
				if grid.cell_at_from(rd, c) == c:
					out.append(_item(K_RACK, _place(rd, xf.basis.x, terrain.height(rd) - 0.04), int(h01(c, 24) * 2.0) % 2))
		"rack":
			out.append(_item(K_RACK, _place(at, fwd, terrain.height(at) - 0.04), int(h01(c, 9) * 2.0) % 2))
		"saltpan":
			# Pans of one works share a bearing, so they read as rows.
			var pan_f: Vector3 = _yawed(dir, floorf(_angle.get_noise_3dv(p * 0.5) * 3.0) * PI / 6.0)
			var size2 := Vector2(SIZE[K_SALTPAN].x, SIZE[K_SALTPAN].z)
			var sp2: Vector2 = _span(dir, pan_f, size2)
			if sp2.y - sp2.x > 0.7:
				return
			out.append(_item(K_SALTPAN, _place(dir, pan_f, sp2.y + 0.03)))
		"mangrove":
			out.append(_item(K_MANGROVE, _place(at, fwd, terrain.height(at) - 0.12), int(h01(c, 9) * 2.0) % 2))
		"boat":
			var lean: Basis = Basis(Vector3.FORWARD, (0.2 + 0.14 * h01(c, 8)) * (1.0 if h01(c, 10) < 0.5 else -1.0))
			out.append(_item(K_BOAT, _place(at, _yawed(at, h01(c, 2) * TAU), terrain.height(at) - 0.02, lean), int(h01(c, 9) * 3.0) % 3, F_WRECKED if h01(c, 25) < 0.5 else 0))


# --- Big things: few, never two together ---------------------------------------------------

## A scaled piece: the drawn size, the footprint and the collider all grow with it.
func _grown(it: Array, k: float, tall: float = 1.0) -> Array:
	it[1] = Transform3D((it[1] as Transform3D).basis.scaled_local(Vector3(k, k * tall, k)), (it[1] as Transform3D).origin)
	it[2] = (it[2] as Vector2) * k
	it[4] = float(it[4]) * k * tall
	return it


## Water on every side of hex c, `rings` deep, with nothing reserved on it.
func _open_water(c: int, rings: int) -> bool:
	for o: int in grid.cells_around(c, rings):
		if not is_water(o) or blocked(o):
			return false
	return true


## Sea stacks in twos and threes, a beacon on its rock, a length of Corran's silt line, lone
## skerries. Rock stands on the corners between hexes: the middle of each hex, where its trash
## floats, stays free to clean. True when hex c is taken.
func _rocks_at_sea(c: int, dir: Vector3, out: Array) -> bool:
	var sea: Dictionary = cfg.get("sea", {})
	var r: float = h01(c, 60)
	var many: float = float(sea.get("stacks", 0.012))
	var marks: float = float(sea.get("seamarks", 0.008))
	var lines: float = float(sea.get("pontoons", 0.006))
	var low: float = float(sea.get("skerries", 0.03))
	if r >= many + marks + lines + low:
		return false
	var free_m: float = float(sea.get("lane_free_m", 32.0))
	var lane: float = lane_m(dir)
	if lane < free_m + 14.0:
		return false
	if r < many:
		if not _open_water(c, 2) or not _first(c, int(sea.get("stack_rings", 5)), 60, many):
			return false
		var cs: PackedVector3Array = grid.corners(c)
		var turn: int = int(h01(c, 61) * 6.0)
		if h01(c, 62) < float(sea.get("arch", 0.3)):
			var a: Vector3 = cs[turn % cs.size()].normalized()
			var it: Array = _item(K_STACK, _place(dir, dir.cross(_tangent(dir, a - dir)), sea_h(dir)), ARCH)
			it[2] = Vector2(27.0, 10.0)
			out.append(_grown(it, 1.0, lerpf(0.9, 1.25, h01(c, 63))))
			return true
		var n: int = 2 if h01(c, 64) < 0.45 else 3
		for k: int in mini(n, cs.size() / 2):
			var d: Vector3 = cs[(turn + k * 2) % cs.size()].normalized()
			var v: int = [0, 1, 2, 4, 0][int(h01(c, 65) * 5.0) % 5] if k == 0 else [5, 2, 5, 1, 4][int(h01(c, 65 + k) * 5.0) % 5]
			var big: float = lerpf(0.9, 1.12, h01(c, 68)) if k == 0 else lerpf(0.55, 0.82, h01(c, 68 + k))
			out.append(_grown(_item(K_STACK, _place(d, _yawed(d, h01(c, 72 + k) * TAU), sea_h(d)), v), big, lerpf(0.85, 1.2, h01(c, 76 + k))))
		return true
	var corner: Vector3 = grid.corners(c)[0].normalized()
	if r < many + marks:
		if _open_water(c, 1) and _first(c, 6, 60, many + marks, many):
			out.append(_item(K_SEAMARK, _place(corner, _yawed(corner, h01(c, 61) * TAU), sea_h(corner)), int(h01(c, 62) * 2.0) % 2))
			return true
		return false
	if r < many + marks + lines:
		if _open_water(c, 1) and _first(c, 5, 60, many + marks + lines, many + marks):
			# Its lengths lie on the lines between hexes, end to end.
			var cs2: PackedVector3Array = grid.corners(c)
			var e: Vector3 = (cs2[0] + cs2[1]).normalized()
			out.append(_item(K_PONTOON, _place(e, cs2[1] - cs2[0], sea_h(e))))
			return true
		return false
	if not _open_water(c, 1):
		return false
	out.append(_grown(_item(K_SKERRY, _place(corner, _yawed(corner, h01(c, 61) * TAU), sea_h(corner)), int(h01(c, 62) * 3.0) % 3), lerpf(0.65, 1.1, h01(c, 63)), lerpf(0.8, 1.5, h01(c, 64))))
	return true


## Whether hex c rolls lowest of the rolls between `from` and `below` within `rings`.
func _first(c: int, rings: int, salt: int, below: float, from: float = 0.0) -> bool:
	var v: float = h01(c, salt)
	for o: int in grid.cells_around(c, rings):
		var w: float = h01(o, salt)
		if o != c and w < below and w >= from and (w < v or (w == v and o < c)):
			return false
	return true


## The one big thing of its stretch of land: a salt mill, a daymark, a net loft, an upturned
## hull somebody lived in, a water tower, a lookout; on a shore sometimes a wreck's ribs.
func _mark_on_land(c: int, dir: Vector3, out: Array) -> bool:
	var land: Dictionary = cfg.get("marks", {})
	var share: float = float(land.get("share", 0.02))
	if h01(c, 80) >= share or not _first(c, int(land.get("rings", 4)), 80, share):
		return false
	var water := Vector3.ZERO
	var n: int = 0
	for o: int in grid.cells_around(c, 1):
		if is_water(o):
			water += grid.centers[o]
			n += 1
		elif blocked(o):
			return false
	var kind: int = K_MARK
	var v: int = [0, 1, 2, 4, 2, 3][int(h01(c, 81) * 6.0) % 6]
	if n > 0:
		v = [3, 5, 1, 5][int(h01(c, 81) * 4.0) % 4]
		if h01(c, 82) < 0.35:
			kind = K_RIBS
			v = int(h01(c, 81) * 2.0) % 2
	var fwd: Vector3 = _tangent(dir, water / n - dir).rotated(dir, (h01(c, 83) - 0.5) * 0.7) if n > 0 else _yawed(dir, h01(c, 83) * TAU)
	if kind == K_RIBS:
		fwd = fwd.rotated(dir, PI * 0.5 + (h01(c, 84) - 0.5))
	var size := Vector2(SIZE[kind].x, SIZE[kind].z)
	var sp: Vector2 = _span(dir, fwd, size)
	if sp.y - sp.x > float(land.get("max_slope_m", 1.3)):
		return false
	out.append(_item(kind, _place(dir, fwd, lerpf(sp.x, sp.y, 0.7) if kind == K_MARK else sp.x + 0.05), v, F_WRECKED if kind == K_RIBS and h01(c, 85) < 0.5 else 0))
	return true


## Small things beside a hex's own piece, or on an empty one: boulders, driftwood on the tide
## line, a run of sand fence, crab pots by a shack, marram.
func _extras(c: int, dir: Vector3, n_water: int, water_sum: Vector3, out: Array) -> void:
	var ex: Dictionary = cfg.get("extras", {})
	var shore: bool = n_water > 0
	var own: Array = out[0] if not out.is_empty() else []
	var own_r: float = (own[2] as Vector2).length() * 0.5 if not own.is_empty() else 0.0
	var own_at: Vector3 = (own[1] as Transform3D).origin.normalized() if not own.is_empty() else dir
	var first: Vector3 = _yawed(dir, h01(c, 30) * TAU)
	var seaward: Vector3 = _tangent(dir, water_sum / n_water - dir) if shore else first
	var gap: float = float(cfg.get("min_gap_m", 2.4))
	var solid: bool = not own.is_empty() and float(own[4]) > 0.0
	# One solid thing at most, on the far side of the hex's own.
	var roll: float = h01(c, 31)
	var rocks: float = float(ex.get("rocks_shore" if shore else "rocks", 0.08))
	if roll < rocks:
		var k: float = lerpf(0.55, 1.15, h01(c, 32))
		var it: Array = _item(K_ROCKS, _place(dir, first, 0.0), int(h01(c, 33) * 4.0) % 4)
		it = _grown(it, k)
		var r: float = (it[2] as Vector2).length() * 0.5
		var at: Vector3 = _shift(dir, first, 4.0)
		if solid:
			var need: float = own_r + r + gap
			at = _shift(own_at, first, need)
		if grid.cell_at_from(at, c) == c:
			it[1] = Transform3D((it[1] as Transform3D).basis, at * (_R + _span(at, first, it[2]).x))
			out.append(it)
	elif not own.is_empty() and int(own[0]) in [K_SHACK, K_SHED] and h01(c, 34) < float(ex.get("pots", 0.4)):
		var side: Vector3 = (own[1] as Transform3D).basis.x * (1.0 if h01(c, 35) < 0.5 else -1.0)
		var at2: Vector3 = _shift(own_at, side, own_r + SIZE[K_POTS].x * 0.55 + gap)
		if grid.cell_at_from(at2, c) == c:
			out.append(_item(K_POTS, _place(at2, side.cross(at2), terrain.height(at2)), int(h01(c, 36) * 2.0) % 2))
	var clear := func(at: Vector3, r: float) -> bool:
		if grid.cell_at_from(at, c) != c:
			return false
		for e: Array in out:
			if at.angle_to((e[1] as Transform3D).origin) * _R < (e[2] as Vector2).length() * 0.5 + r:
				return false
		return true
	if shore and h01(c, 37) < float(ex.get("drift", 0.3)):
		var at3: Vector3 = _shift(_shift(dir, seaward, 5.6), seaward.cross(dir), (h01(c, 38) - 0.5) * 5.0)
		if clear.call(at3, 1.6):
			out.append(_item(K_DRIFT, _place(at3, seaward.cross(dir).rotated(dir, (h01(c, 39) - 0.5) * 0.9), terrain.height(at3) - 0.03), int(h01(c, 41) * 3.0) % 3))
	if h01(c, 42) < float(ex.get("fence_shore" if shore else "fence", 0.03)):
		var at4: Vector3 = _shift(dir, seaward, 1.5 if shore else -4.5)
		var along: Vector3 = seaward.cross(dir)
		if clear.call(at4, 4.0) and _span(at4, along, Vector2(0.8, 8.0)).y - _span(at4, along, Vector2(0.8, 8.0)).x < 0.5:
			out.append(_item(K_FENCE, _place(at4, along, terrain.height(at4) - 0.02), int(h01(c, 43) * 2.0) % 2))
	for k: int in 2:
		if h01(c, 44 + k) < float(ex.get("marram_shore" if shore else "marram", 0.2)):
			var at5: Vector3 = _shift(dir, _yawed(dir, h01(c, 46 + k) * TAU), 2.0 + 5.0 * h01(c, 48 + k))
			if clear.call(at5, 1.4):
				out.append(_item(K_MARRAM, _place(at5, _yawed(at5, h01(c, 50 + k) * TAU), terrain.height(at5) - 0.02), int(h01(c, 52 + k) * 3.0) % 3))


# --- The final list: gaps kept -------------------------------------------------------------

static func _prio(e: Array) -> float:
	return 1000.0 if int(e[5]) & F_ROUTE else (e[2] as Vector2).length() * 0.5


## A hex's pieces after the neighbours are looked at: a solid piece is dropped when it would
## stand closer than min_gap_m to a bigger one next door (a tie goes to the lower hex id), so
## Lumi and the robots always have a way between two things.
func decide(c: int) -> Array:
	var v: Variant = _decided.get(c)
	if v != null:
		return v
	var mine: Array = _candidate(c)
	var out: Array = mine
	var any_solid: bool = false
	var gives: bool = false  # a walk-through piece of ours that must not lie inside a neighbour's solid one
	for e: Array in mine:
		if float(e[4]) > 0.0 and int(e[0]) != K_TRACK:
			any_solid = true
			break
		elif not int(e[5]) & F_ROUTE:
			gives = true
	if any_solid or gives:
		var gap: float = float(cfg.get("min_gap_m", 2.4))
		out = []
		var around: PackedInt32Array = grid.cells_around(c, 2)
		for e: Array in mine:
			var keep: bool = true
			var soft: bool = float(e[4]) <= 0.0
			if not soft or not int(e[5]) & F_ROUTE:
				var r1: float = (e[2] as Vector2).length() * 0.5
				var p1: Vector3 = (e[1] as Transform3D).origin
				for o: int in around:
					if o == c:
						continue
					for t: Array in _candidate(o):
						if float(t[4]) <= 0.0:
							continue
						var pr: float = _prio(t) - _prio(e)
						if not soft and (pr < 0.0 or (pr == 0.0 and o > c)):
							continue  # that one yields
						if p1.distance_to((t[1] as Transform3D).origin) < r1 + (t[2] as Vector2).length() * 0.5 + (-0.4 if soft else gap):
							keep = false
							break
					if not keep:
						break
			if keep:
				out.append(e)
	_decided[c] = out
	return out


func is_decided(c: int) -> bool:
	return _decided.has(c)


func decided_cells() -> Array:
	return _decided.keys()


## No junk mounds on a hex the track crosses.
func is_track_cell(c: int) -> bool:
	if grid == null or c < 0 or c >= grid.cell_count() or is_water(c):
		return false
	for e: Array in _candidate(c):
		if int(e[0]) == K_TRACK:
			return true
	return false

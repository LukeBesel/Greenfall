extends RefCounted
## [F171] Where the three Night Ferry pickups land on a new Verdance of a given seed, and whether
## Lumi can walk to them. The ground is made by the globe's own survey steps without the scene
## (OrbitPlanet: dry_home, _prepare_wend, _hub_picks, _second_on_shore, and the service road as
## _place_hubs lays it); the pickups by the game's own systems/field_relics.gd spot(). Read only.
##
## A pickup counts as collectable when a dry point within the prompt's reach (3 m, the radius
## field_relics registers) lies on a hex that a walk over land hexes reaches. The walk is checked
## from Landing Yard and from Garden Row, the two ends of the trail, with the bridge down (its
## deck is water) and with it repaired.

const Ferry := preload("res://systems/field_relics.gd")
const REACH_M := 3.0
const WATER := 5

var globe: OrbitPlanet
var picks: Array[int] = []
var home := -1
var garden := -1
var road := false
var deck: Dictionary = {}
var _open := false
var _flood: Dictionary = {}


func build(planet_seed: int) -> void:
	globe = OrbitPlanet.new()
	globe.seed_value = planet_seed
	globe.spec = GlobeSpec.of("verdance")
	globe.shore_v = JourneyGround.VERSION
	globe.bellford_v = BellfordRiver.VERSION
	var f := int(globe.spec.get("frequency", GlobeSpec.VERDANCE_FREQ))
	var count := int(globe.spec.get("hub_count", 10))
	globe.grid = SphereGrid.for_freq(f, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(planet_seed, SphereGrid.level_of_freq(f), GlobeSpec.HEX_M)
	globe.terrain = SphereTerrain.new(globe.grid, planet_seed)
	var p := globe.planet
	p.generate()
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, p.hubs[0], sea, globe.shore_v)
	var second := globe._shore_site(count)
	globe._prepare_wend(sea, count, second, {})
	picks = globe._hub_picks(count)
	globe._second_on_shore(picks)
	home = picks[0]
	garden = picks[second] if second > 0 else -1
	globe.terrain.set_cell_elevation(p.elevation, 14.0, sea)
	if garden >= 0 and JourneyGround.dry_line(p, home, garden):
		var cfg: Dictionary = JourneyGround.cfg()["second"]
		globe.terrain.service_road(globe.grid.centers[home], globe.grid.centers[garden], float(cfg["road_clear_m"]), float(cfg["road_inset_m"]))
	road = globe.terrain.service_clear_m > 0.0
	var geo: Dictionary = globe.bellford
	var span: Dictionary = geo.get("bridge", {})
	var n := float(span.get("a", 0.0))
	var hint := home
	while not span.is_empty() and n <= float(span.get("b", 0.0)):
		hint = int(p.grid.nearest_from(BellfordRiver.to_dir(geo, (geo["N"] as Vector2) * n), hint))
		deck[hint] = true
		n += 0.5


func free_all() -> void:
	globe.free()


func dry(c: int) -> bool:
	return int(globe.planet.state[c]) != WATER


## Every land hex a walk from `from` reaches (flood fill; the bridge deck counts when `bridge`).
func reach(from: int, bridge: bool) -> Dictionary:
	var key := "%d|%s" % [from, bridge]
	if _flood.has(key):
		return _flood[key]
	var seen: Dictionary = {from: true}
	var todo: Array[int] = [from]
	while not todo.is_empty():
		var c: int = todo.pop_back()
		for nb: int in globe.grid.neighbors(c):
			if not seen.has(nb) and (dry(nb) or (bridge and deck.has(nb))):
				seen[nb] = true
				todo.append(nb)
	_flood[key] = seen
	return seen


## The pickups as the game places them: [{id, pos, cell, metres from home, dry, points}], points =
## the centre and eight points REACH_M * 0.8 around it with their hex.
func pickups() -> Array[Dictionary]:
	var t := globe.terrain
	var home_dir: Vector3 = globe.grid.centers[home]
	var axis: Vector3 = t.service_normal if road else SphereGrid.frame(home_dir).x
	var out: Array[Dictionary] = []
	var defs := Ferry.catalog()
	for i: int in defs.size():
		var pos: Vector3 = Ferry.spot(home_dir, axis, t.R, i)
		var up := pos.normalized()
		var frame := SphereGrid.frame(up)
		var points: Array[Dictionary] = [{"pos": pos, "cell": globe.grid.cell_at_exact(up)}]
		for k: int in 8:
			var a := TAU * k / 8.0
			var q: Vector3 = (pos + (frame.x * cos(a) + frame.z * sin(a)) * REACH_M * 0.8).normalized()
			points.append({"pos": q * t.R, "cell": globe.grid.cell_at_exact(q)})
		out.append({"id": str(defs[i].id), "pos": pos, "cell": int(points[0].cell), "m": home_dir.angle_to(up) * t.R,
			"dry": dry(int(points[0].cell)), "on_road": t.on_service_road(pos), "points": points})
	return out


## How many of a pickup's points are dry and walkable from `from`.
func approach(pick: Dictionary, from: int, bridge: bool) -> int:
	var land := reach(from, bridge)
	var n := 0
	for q: Dictionary in pick.points:
		if dry(int(q.cell)) and land.has(int(q.cell)):
			n += 1
	return n


## A ground direction Lumi can stand on by TargetReach's ground rules that need no scene: dry and
## not steep. Buildings and colliders are not known here (they need the live town).
func stand(d: Vector3) -> bool:
	if not dry(globe.grid.cell_at_exact(d)):
		return false
	var t := globe.terrain
	var f := SphereGrid.frame(d)
	var h0 := t.height(d)
	for o: Vector3 in [f.x, f.z, -f.x, -f.z]:
		if absf(t.height((d * t.R + o).normalized()) - h0) > TargetReach.MAX_RISE:
			return false
	return true


## TargetReach.escapes with stand() as the ground rule (same walk, same limits).
func escapes(d: Vector3) -> bool:
	if not stand(d):
		return false
	var f := SphereGrid.frame(d)
	var r := globe.terrain.R
	var lim := int(TargetReach.ESCAPE_M / TargetReach.STEP_M)
	var seen: Dictionary = {Vector2i.ZERO: true}
	var stack: Array[Vector2i] = [Vector2i.ZERO]
	var n := 0
	while not stack.is_empty() and n < TargetReach.MAX_FLOOD:
		var at: Vector2i = stack.pop_back()
		n += 1
		if at.x * at.x + at.y * at.y >= lim * lim:
			return true
		var nxt: Array[Vector2i] = []
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = at + o
			if seen.has(q):
				continue
			seen[q] = true
			if stand((d * r + (f.x * q.x + f.z * q.y) * TargetReach.STEP_M).normalized()):
				nxt.append(q)
		nxt.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
		stack.append_array(nxt)
	return n >= TargetReach.MAX_FLOOD


## Where the game stands the pickup: TargetReach.beacon_point's rule (the spot itself when it is
## free and leads out, else open_spot's ring search to SEARCH_M) on stand(). {pos, moved_m, found}.
func placed(pos: Vector3) -> Dictionary:
	var d := pos.normalized()
	var big := globe.terrain.R
	if escapes(d):
		return {"pos": d * big, "moved_m": 0.0, "found": true}
	var f := SphereGrid.frame(d)
	var r := TargetReach.STEP_M * 1.5
	while r <= TargetReach.SEARCH_M:
		var k_n := maxi(8, int(TAU * r / (TargetReach.STEP_M * 1.5)))
		var a0 := float(hash(Vector2i(int(r * 10.0), 7)) % 360) * PI / 180.0
		for k: int in k_n:
			var a := a0 + TAU * k / k_n
			var q: Vector3 = (d * big + (f.x * cos(a) + f.z * sin(a)) * r).normalized()
			if escapes(q):
				return {"pos": q * big, "moved_m": r, "found": true}
		r += TargetReach.STEP_M * 1.5
	return {"pos": d * big, "moved_m": 0.0, "found": false}


## One seed's verdict. Per pickup: where the plan puts it (dry, walkable points) and where the
## game's placement rule then stands it (moved_m, found, walkable from each end).
func report() -> Dictionary:
	var land_home := reach(home, false)
	var land_garden := reach(garden, false) if garden >= 0 else {}
	var got_home := 0
	var got_garden := 0
	var rows: Array[Dictionary] = []
	var from_home := 0
	var from_garden := 0
	var with_bridge := 0
	for pick: Dictionary in pickups():
		var row := {"id": pick.id, "m": pick.m, "dry": pick.dry, "on_road": pick.on_road,
			"home": approach(pick, home, false), "home_bridge": approach(pick, home, true),
			"garden": approach(pick, garden, false) if garden >= 0 else 0}
		var at := placed(pick.pos)
		var cell: int = globe.grid.cell_at_exact((at.pos as Vector3).normalized())
		row["moved_m"] = at.moved_m
		row["found"] = at.found
		row["got_home"] = bool(at.found) and land_home.has(cell)
		row["got_garden"] = bool(at.found) and land_garden.has(cell)
		got_home += 1 if row.got_home else 0
		got_garden += 1 if row.got_garden else 0
		from_home += 1 if int(row.home) > 0 else 0
		from_garden += 1 if int(row.garden) > 0 else 0
		with_bridge += 1 if int(row.home_bridge) > 0 else 0
		rows.append(row)
	return {"road": road, "garden_placed": garden >= 0, "home_dry": dry(home), "from_home": from_home, "from_garden": from_garden,
		"got_home": got_home, "got_garden": got_garden, "with_bridge": with_bridge, "rows": rows}

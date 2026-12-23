extends GutTest
## [anvil-checks] Where Lumi's pocket rescue fires at Anvil's bases. The rescue (player/patch.gd,
## TargetReach.shut_in) floods over free ground in 0.5 m steps: a step is shut when a 0.9 m box at
## knee height meets a collider, or when the site's own surface rises more than a walkable slope.
## This plays the same rule over each base in its own flat frame and lists every spot under open sky
## that Lumi can stand on (no higher than he hops) with no way out to the edge of the base, by
## today's rule and by the rule the anvil-checks report asks for. Run with -glog=2 for the list.

const STEP: float = 0.5
const R_M: float = 46.0
const SURFACE_M: float = 1.6  # TargetReach.SURFACE_M
const PROBE := Vector3(0.9, 0.7, 0.9)  # TargetReach.PROBE
const PROBE_Y: float = 0.7  # TargetReach.PROBE_Y
const MAX_RISE: float = 0.62  # TargetReach.MAX_RISE
const HUBS: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]  # one base of each of the ten kinds
## Points per kind of base that stay shut in even with a drop counted as a way out, on 23 Dec 2026
## (walled back yards at Furnace Row, the inside of a hopper at Barge Cut, gaps between crates).
## A base may not get worse than this by more than MARGIN; bring a number down when one is fixed.
const KNOWN: Dictionary = {"foundry_yard": 40, "rolling_mill": 15, "furnace_row": 235, "rail_depot": 1, "slag_quarry": 5,
	"cooling_towers": 22, "ore_dock": 50, "lava_forge": 19, "ruined_smelter": 3, "foundry_tower": 6}
const MARGIN: int = 15
const REACH_M: float = 1.0  # a surface higher than this is out of Lumi's reach (his hop: data/patch.json jump)

var _planet: String


func before_all() -> void:
	_planet = PlanetCfg.current
	PlanetCfg.use_planet("anvil")


func after_all() -> void:
	PlanetCfg.use_planet(_planet)


func _site(hub: int) -> SitePrefab:
	var p := SitePrefab.new()
	p.planet_id = "anvil"
	p.site_id = SiteBuilders.hub_prefab("anvil", hub)
	p.start_yard = hub == 0
	SiteBuilders.configure(p, {"hub_index": hub, "seed": 4471})
	add_child_autofree(p)
	p.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 4000.0 + 400.0 * hub))
	await p.build()
	await get_tree().physics_frame
	await get_tree().physics_frame
	return p


## Reads the base once: every 0.5 m point's surface height (what TargetReach._surface_h sees),
## whether something is overhead (inside a hollow shape or under a roof), and a box query to ask
## whether Lumi's probe box fits at a point with his feet `up` metres over the ground.
var _space: PhysicsDirectSpaceState3D
var _o: Vector3
var _q: PhysicsShapeQueryParameters3D
var _fits: Dictionary = {}


func _fit(c: Vector2i, up: float) -> bool:
	var key := Vector3i(c.x, c.y, roundi(up * 20.0))
	if not _fits.has(key):
		_q.transform = Transform3D(Basis.IDENTITY, _o + Vector3(c.x * STEP, PROBE_Y + up, c.y * STEP))
		_fits[key] = _space.intersect_shape(_q, 1).is_empty()
	return _fits[key]


## fixed false: the game's rule today (a step is shut when the box at the new point's own level
## meets a collider, or the surface differs by more than a walkable slope, up or down).
## fixed true: the rule this report asks for (a drop is a way out, and stepping down the box is
## tried at the level he comes from, so the side of the slab he stands on is not a wall).
## Returns {"free": points he can stand on under open sky, "shut": those with no way to the edge, "h"}.
func _survey(p: SitePrefab, fixed: bool = false) -> Dictionary:
	_space = p.get_world_3d().direct_space_state
	_o = p.global_position
	_fits.clear()
	var n: int = int(R_M / STEP)
	var box := BoxShape3D.new()
	box.size = PROBE
	_q = PhysicsShapeQueryParameters3D.new()
	_q.shape = box
	_q.collision_mask = 1
	var high: Dictionary = {}
	var open: Dictionary = {}
	for zi: int in range(-n, n + 1):
		for xi: int in range(-n, n + 1):
			if xi * xi + zi * zi > n * n:
				continue
			var c := Vector2i(xi, zi)
			var g: Vector3 = _o + Vector3(xi * STEP, 0.0, zi * STEP)
			var hit: Dictionary = _space.intersect_ray(PhysicsRayQueryParameters3D.create(g + Vector3.UP * SURFACE_M, g - Vector3.UP * 0.05, 1))
			var h: float = maxf(0.0, (hit["position"] as Vector3).y - _o.y) if not hit.is_empty() else 0.0
			high[c] = h
			var sky: Dictionary = _space.intersect_ray(PhysicsRayQueryParameters3D.create(g + Vector3.UP * 150.0, g + Vector3.UP * (h + 0.1), 1))
			if sky.is_empty() and _fit(c, h):
				open[c] = true
	var seen: Dictionary = {}
	var todo: Array[Vector2i] = []
	for c: Vector2i in open:
		if c.length_squared() >= (n - 2) * (n - 2):
			seen[c] = true
			todo.append(c)
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for s: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var c: Vector2i = at + s  # the flood runs from the edge inwards: Lumi's own step is c -> at
			if seen.has(c) or not high.has(c):
				continue
			var rise: float = float(high[at]) - float(high[c])
			var ok: bool
			if fixed:
				ok = rise <= STEP * MAX_RISE and _fit(at, maxf(float(high[at]), float(high[c])))
			else:
				ok = absf(rise) <= STEP * MAX_RISE and _fit(at, float(high[at])) and _fit(c, float(high[c]))
			if ok:
				seen[c] = true
				todo.append(c)
	var shut: Array[Vector2i] = []
	for c: Vector2i in open:
		if not seen.has(c):
			shut.append(c)
	return {"free": open.size(), "shut": shut, "h": high}


## Groups touching pocket points: [[size, centre x, centre z, lowest, highest surface], ...], big first.
func _groups(shut: Array[Vector2i], high: Dictionary) -> Array:
	var left: Dictionary = {}
	for c: Vector2i in shut:
		left[c] = true
	var out: Array = []
	while not left.is_empty():
		var first: Vector2i = left.keys()[0]
		left.erase(first)
		var todo: Array[Vector2i] = [first]
		var sum := Vector2.ZERO
		var k: int = 0
		var lo: float = INF
		var hi: float = -INF
		while not todo.is_empty():
			var at: Vector2i = todo.pop_back()
			sum += Vector2(at) * STEP
			k += 1
			lo = minf(lo, float(high[at]))
			hi = maxf(hi, float(high[at]))
			for s: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if left.has(at + s):
					left.erase(at + s)
					todo.append(at + s)
		out.append([k, sum.x / k, sum.y / k, lo, hi])
	out.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	return out


## The heading the base's yard is turned to (AnvilSites._vary).
func _heading(p: SitePrefab) -> float:
	for n: Node in p.content.find_children("AnvilSite_*", "Node3D", true, false):
		return (n as Node3D).rotation.y
	return 0.0


## Pocket points Lumi can get to: the group's lowest surface is no higher than he hops.
func _low(groups: Array) -> int:
	var k: int = 0
	for g: Array in groups:
		if float(g[3]) <= REACH_M:
			k += int(g[0])
	return k


func test_where_the_rescue_fires_at_each_kind_of_base() -> void:
	var total_rule: int = 0
	var total_real: int = 0
	for hub: int in HUBS:
		var p: SitePrefab = await _site(hub)
		var rule: Dictionary = _survey(p)  # the game's rule today: a drop shuts a step like a rise
		var real: Dictionary = _survey(p, true)  # the rule asked for: a drop is a way out
		var g_rule: Array = _groups(rule["shut"], rule["h"])
		var g_real: Array = _groups(real["shut"], real["h"])
		var n_rule: int = _low(g_rule)
		var n_real: int = _low(g_real)
		total_rule += n_rule
		total_real += n_real
		gut.p("[anvil-pockets] base %d %s (%s): %d standing points; the rescue fires at %d of them today, at %d with a drop counted as a way out" % [hub + 1, HubPlan.hub_name("anvil", hub), p.site_id, int(rule["free"]), n_rule, n_real])
		var yaw := Transform2D(_heading(p), Vector2.ZERO)  # to the design's own metres, as anvil_hubs.gd writes them
		var shown: int = 0
		for g: Array in g_real:
			if float(g[3]) <= REACH_M and shown < 6:
				shown += 1
				var at: Vector2 = yaw * Vector2(g[1], g[2])
				gut.p("    hollow: %4d points round x %.1f z %.1f (the design's own metres), surface %.2f to %.2f m up" % [int(g[0]), at.x, at.y, float(g[3]), float(g[4])])
		shown = 0
		for g: Array in g_rule:
			if float(g[3]) <= REACH_M and float(g[3]) > 0.05 and shown < 4:
				shown += 1
				var at: Vector2 = yaw * Vector2(g[1], g[2])
				gut.p("    raised: %4d points round x %.1f z %.1f, surface %.2f to %.2f m up" % [int(g[0]), at.x, at.y, float(g[3]), float(g[4])])
		assert_gt(int(rule["free"]), 4000, "%s: most of the base is open ground" % p.site_id)
		assert_lte(n_real, int(KNOWN.get(p.site_id, 0)) + MARGIN, "%s has no more spots Lumi cannot leave than on 23 Dec" % p.site_id)
		p.free()
	gut.p("[anvil-pockets] ten kinds of base: the rescue fires at %d points today, at %d with a drop counted as a way out" % [total_rule, total_real])

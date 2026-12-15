extends RefCounted
## F149. Two pieces for "which way is home" on a long walk. Not wired.
##
## 1. road_aim(): the service road as a guide in BOTH directions. The live
##    WalkRoute.road_turn only guides toward the road's far end (its first test,
##    `normal.cross(here).dot(dest - at) <= 0`, returns nothing when the goal lies back
##    toward the road's start), so the walk home falls back to a straight bearing.
##    road_aim gives the same aim as the live code outbound and its mirror image
##    homeward. It is only the aim point; the live wall, bank and floor probes still
##    apply to the steps (WalkRoute.guide, Bellford._bank_target).
## 2. nearest_base() and home_for(): which base "home" should mean. The live home badge
##    always points at the first yard (Waypoint.home_site). nearest_base walks dry land
##    outward from Lumi and returns the first usable base it meets; home_for keeps the
##    last active station unless another base is clearly nearer, so the answer does not
##    flip back and forth at the halfway point.

const LEAD_ON_ROAD_M := 105.0   # WalkRoute.road_turn's own leads
const LEAD_OFF_ROAD_M := 32.0
const MIN_M := 150.0            # below this the live code points straight at the goal


## Aim point on the road for a walk from `at` to `dest`, or Vector3.ZERO when the road is
## no help (no road, goal close by, or the goal is nowhere near either end of the road).
## terrain: SphereTerrain (service_normal, service_mid, service_limit, service_clear_m, R).
static func road_aim(terrain: Object, at: Vector3, dest: Vector3, end_reach_m: float = 250.0) -> Vector3:
	if terrain == null or float(terrain.service_clear_m) <= 0.0 or at.distance_to(dest) < MIN_M:
		return Vector3.ZERO
	var normal: Vector3 = terrain.service_normal
	var r: float = terrain.R
	var half: float = acos(float(terrain.service_limit))
	var entry: Vector3 = (terrain.service_mid as Vector3).rotated(normal, -half)
	var length := 2.0 * half * r
	var here := at.slide(normal).normalized()
	var along := entry.signed_angle_to(here, normal) * r
	var goal_along := entry.signed_angle_to(dest.slide(normal).normalized(), normal) * r
	var goal_off := absf(dest.normalized().dot(normal)) * r
	# The road only helps when the goal sits at one of its ends.
	var forward := goal_along > along
	if goal_off > end_reach_m or (forward and goal_along < length - end_reach_m) or (not forward and goal_along > end_reach_m):
		return Vector3.ZERO
	var lead := LEAD_ON_ROAD_M if terrain.on_service_road(at) else LEAD_OFF_ROAD_M
	var to := clampf(along + lead, 0.0, length) if forward else clampf(along - lead, 0.0, length)
	return terrain.ground(entry.rotated(normal, to / r))


## The first usable base reached walking outward over passable cells from `from`:
## {"base": index, "steps": cells walked} or {"base": -1} if none within `limit` cells.
## bases: {cell: base index}. passable: Callable(cell) -> bool. Cost is bounded by `limit`.
static func nearest_base(grid: Object, passable: Callable, from: int, bases: Dictionary, limit: int = 60000) -> Dictionary:
	if bases.has(from):
		return {"base": int(bases[from]), "steps": 0, "seen": 1}
	var dist := {from: 0}
	var queue := PackedInt32Array([from])
	var head := 0
	while head < queue.size() and dist.size() < limit:
		var c := queue[head]
		head += 1
		for nb: int in grid.neighbors(c):
			if dist.has(nb):
				continue
			if bases.has(nb):
				return {"base": int(bases[nb]), "steps": int(dist[c]) + 1, "seen": dist.size()}
			if passable.call(nb):
				dist[nb] = int(dist[c]) + 1
				queue.append(nb)
	return {"base": -1, "steps": -1, "seen": dist.size()}


## Which base to call home. Keeps the last active station unless the nearest usable base
## is nearer by more than `slack` (0.25 = a quarter shorter), or the last one cannot be
## walked to at all (last_steps < 0).
static func home_for(nearest: int, nearest_steps: int, last: int, last_steps: int, slack: float = 0.25) -> int:
	if nearest < 0:
		return last
	if last < 0 or last_steps < 0 or nearest == last:
		return nearest
	return nearest if float(nearest_steps) < float(last_steps) * (1.0 - slack) else last

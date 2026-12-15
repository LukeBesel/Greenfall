extends RefCounted
## [f034] The way out for a robot caught inside a footprint that has just grown over it.
##
## SphereCrew._free_spot tries 12 directions at 3, 5, 8, 12 and 17 m and takes the first spot
## whose centre is clear, then sets the robot there: at least 3 m even from 20 cm inside an edge,
## across whatever stands between, into a walled pocket or onto the far side of the next
## station, and a wide robot lands with its side in a wall. This finds the nearest spot where the
## whole body is clear, reached by a straight line that leaves only the footprints the robot is
## already inside, on dry ground, from which the open yard can still be reached; and hands back
## the line to drive rather than a jump. Standalone geometry over the crew's obstacle circles.

const FootprintRoute := preload("res://systems/fable/f031/footprint_route.gd")
## Ring spacing and directions of the search (m, count).
const STEP_M: float = 0.2
const DIRS: int = 32
## No exit further than this is offered: beyond it is "a distant zone" (m).
const MAX_M: float = 12.0
const SLACK_M: float = 0.03
## How many separate patches of open ground are checked for leading out (each is one route search).
const POCKET_TRIES: int = 6

var radius: float


func _init(p_radius: float) -> void:
	radius = p_radius


## The exit for a robot of body radius `body_m` standing at `at` (unit dir).
## `circles`: [[dir, radius_m], ...] near it (SphereCrew._site_obs, or SphereSwarm.obstacles_near).
## `anchor`: a spot known to be open ground the robot belongs with (its pad, its Bay's rollout);
## Vector3.ZERO skips the leads-out check. `dry`: Callable(dir) -> bool, or an invalid Callable.
## Returns {trapped, ok, spot, moved_m, through: how many footprints it stands in, why}.
## trapped false: it is already clear, spot == at. ok false: no safe exit inside MAX_M (why says).
func find(at: Vector3, body_m: float, circles: Array, anchor: Vector3 = Vector3.ZERO, dry: Callable = Callable()) -> Dictionary:
	var need: float = body_m + SLACK_M
	var near: Array = []
	for ob: Array in circles:
		if at.angle_to(ob[0]) * radius <= MAX_M + float(ob[1]) + need:
			near.append(ob)
	var holding: Array = []  # the footprints it is inside: the only ones its way out may pass through
	var others: Array = []
	for ob: Array in near:
		if at.angle_to(ob[0]) * radius < float(ob[1]) + body_m:
			holding.append(ob)
		else:
			others.append(ob)
	var out: Dictionary = {"trapped": not holding.is_empty(), "ok": true, "spot": at, "moved_m": 0.0, "through": holding.size(), "why": ""}
	if holding.is_empty():
		return out
	out["ok"] = false
	out["why"] = "none within %.0f m" % MAX_M
	var side: Vector3 = SphereMath.any_perpendicular(at).normalized()
	# The straight way out of the nearest edge first: usually the answer, and exact.
	var tries: Array = []
	for ob: Array in holding:
		var away: Vector3 = SphereMath.tangent(at - (ob[0] as Vector3), at)
		if away.length() > 1e-9:
			var gap: float = float(ob[1]) + need - at.angle_to(ob[0]) * radius
			tries.append([gap + 0.01, SphereMath.advance(at, away.normalized(), (gap + 0.01) / radius)[0]])
	var rings: int = ceili(MAX_M / STEP_M)
	for ring: int in range(1, rings + 1):
		var m: float = STEP_M * ring
		for k: int in DIRS:
			tries.append([m, SphereMath.advance(at, side.rotated(at, TAU * (float(k) + 0.5 * (ring % 2)) / DIRS), m / radius)[0]])
	tries.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var planner: FootprintRoute = null
	var pocket_left: int = POCKET_TRIES
	var dead: Array[Vector3] = []
	for t: Array in tries:
		var q: Vector3 = t[1]
		if SphereObstacles.swept_clearance(q, q, near, radius) < need:
			continue  # the body would still touch something there
		if not others.is_empty() and SphereObstacles.swept_clearance(at, q, others, radius) < need:
			out["why"] = "the only ways out cross another footprint"
			continue  # the line out passes through a station it was not inside
		if dry.is_valid() and not bool(dry.call(q)):
			out["why"] = "the only ways out end in water"
			continue
		if anchor != Vector3.ZERO:
			# Open ground in plain sight of a spot already found to be a pocket is the same pocket.
			var same: bool = false
			for bad: Vector3 in dead:
				if SphereObstacles.swept_clearance(q, bad, near, radius) >= need:
					same = true
					break
			if same:
				continue
			if pocket_left <= 0:
				break
			pocket_left -= 1
			if planner == null:
				planner = FootprintRoute.new(at, radius)
				var wide: Array = []
				for ob: Array in circles:
					if at.angle_to(ob[0]) * radius <= at.angle_to(anchor) * radius + 60.0:
						wide.append(ob)
				planner.set_circles("all", wide)
			var way: Dictionary = planner.plan(q, anchor, body_m)
			if not bool(way["ok"]) or float(way["start_moved_m"]) > 0.0:
				out["why"] = "the nearest ways out are closed pockets"
				dead.append(q)
				continue
		out["ok"] = true
		out["why"] = ""
		out["spot"] = q
		out["moved_m"] = float(t[0])
		return out
	return out


## Seconds the drive out takes at `speed` m/s: the bound on recovery (MAX_M / speed at worst).
static func recovery_s(moved_m: float, speed: float) -> float:
	return moved_m / maxf(speed, 0.05)

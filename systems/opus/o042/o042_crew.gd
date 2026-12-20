class_name O042Crew
extends SphereCrew
## O042 prototype, not wired into the game. SphereCrew whose set_obstacles also
## re-plans robots already on the move: a route planned before a building
## appeared may lead through it. The production diff in docs/opus/O042.md
## puts the same two lines at the end of SphereCrew.set_obstacles.

const REPLAN_STEP_M := 3.0
var replans := 0


func set_obstacles(key: Variant, circles: Array) -> void:
	var before := blocked.duplicate()
	super.set_obstacles(key, circles)
	# The near bodies' wall list is rebuilt on the next tick; pull_path reads
	# it, so rebuild it now or the new route is pulled straight through.
	_refresh_swarm_obstacles(0.0)
	var fresh := {}
	for c: int in blocked:
		if not before.has(c):
			fresh[c] = true
	_replan_through(fresh, circles)


## Re-plan every moving robot whose remaining way crosses a newly blocked cell,
## to the same final point. Its job, claim, bale and cargo stay as they are.
## No new route (walled in): keep the old one; steering and the stall check
## still apply.
func _replan_through(fresh: Dictionary, circles: Array = []) -> void:
	if fresh.is_empty() and circles.is_empty():
		return
	for u: Dictionary in units:
		if not str(u["mode"]) in ["go", "to_bale", "to_depot", "to_baler", "to_refill"]:
			continue
		var pts := _way_left(u)
		if pts.size() < 2:
			continue
		if not _way_hits(pts, fresh, circles, (u["bot"] as SphereBot).body_radius if u["bot"] != null else 0.7):
			continue
		var end: Vector3 = pts[-1]
		if _in_circles(end, circles):
			continue  # the destination itself is walled: a new route ends there too
		var c := grid.cell_at(end)
		var path := _route_from_worker(u, c)
		if path.is_empty() or path[-1] != c:
			continue
		_go(u, path)
		if end.angle_to(grid.centers[c]) * surface.radius > 0.3:
			_append_goal(u, end)
		replans += 1


func _in_circles(d: Vector3, circles: Array) -> bool:
	for ob: Array in circles:
		if d.angle_to(ob[0]) * surface.radius < float(ob[1]):
			return true
	return false


func _way_left(u: Dictionary) -> Array[Vector3]:
	var pts: Array[Vector3] = [unit_dir(u)]
	var b: SphereBot = u["bot"]
	if b != null:
		if b.goal != Vector3.ZERO:
			pts.append(b.goal)
		pts.append_array(b.path)
	else:
		var r: Dictionary = u["rec"]
		if r.get("goal", Vector3.ZERO) != Vector3.ZERO:
			pts.append(r["goal"])
		for p: Variant in r.get("path", []):
			pts.append(p)
	return pts


## Small machines block no hex (a hex is 17 m): test the swept body against
## the new circles too.
func _way_hits(pts: Array[Vector3], fresh: Dictionary, circles: Array = [], body: float = 0.7) -> bool:
	var hint := grid.cell_at(pts[0])
	for i: int in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var n := maxi(1, int(ceil(a.angle_to(b) * surface.radius / REPLAN_STEP_M)))
		for k: int in n + 1:
			var p := a.slerp(b, float(k) / float(n)).normalized()
			hint = grid.cell_at_from(p, hint)
			if fresh.has(hint):
				return true
			for ob: Array in circles:
				if p.angle_to(ob[0]) * surface.radius < float(ob[1]) + body + 0.3:
					return true
	return false

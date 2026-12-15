extends RefCounted
## [f033] Obstacle changes by difference, and which driving robots they touch.
##
## SphereCrew.set_obstacles rebuilds every group's blocked cells on any change (7 to 9 ms with
## one town loaded, whatever the size of the change) and tells no robot already driving. This
## keeps each group's circles and blocked cells, applies only what differs (per circle), and
## holds the routes in flight: a change returns the robots whose remaining drive now cuts a new
## circle, nearest first, so only those are replanned, a few a tick, and one about to arrive at
## the new wall before its turn can be told to wait. Standalone: not wired into play.

## Routes keep this much more than the body clear of a new circle, or they count as touched (m).
const TOUCH_M: float = 0.05
## A removed circle within this of a held leg may have bent it: worth a shorter replan (m).
const NEAR_REMOVED_M: float = 2.0

var grid: SphereGrid
var radius: float
## Routes keep `margin_m` off walls, as SphereCrew's blocked cells do (-2 m: inflated).
var margin_m: float = -2.0
## cell -> how many circles block it. has() is "blocked".
var blocked: Dictionary = {}
## Goes up with every real change.
var version: int = 0
var _groups: Dictionary = {}  # key -> {sig -> [dir, radius_m]}
var _order: Dictionary = {}  # key -> Array of circles as given (steering wants list order)
var _cells: Dictionary = {}  # sig -> PackedInt32Array, the cells that circle blocks
var _routes: Dictionary = {}  # id -> {from, path, body, cap_dir, cap_m}
var _queue: Array = []  # ids waiting for a replan, nearest impact first
var _impact: Dictionary = {}  # id -> metres along its route to the first new wall


func _init(p_grid: SphereGrid) -> void:
	grid = p_grid
	radius = p_grid.radius_m


static func _sig(ob: Array) -> String:
	var d: Vector3 = ob[0]
	return "%d,%d,%d,%d" % [roundi(d.x * 2e6), roundi(d.y * 2e6), roundi(d.z * 2e6), roundi(float(ob[1]) * 1000.0)]


## Replaces group `key` ([] removes it). Returns {changed, added: circles, removed: circles,
## cells_added, cells_removed: PackedInt32Array (cells whose blocked state flipped),
## touched: ids of held routes that now cut an added circle (nearest impact first),
## improvable: ids whose route passes close to a removed circle}.
func set_group(key: Variant, circles: Array) -> Dictionary:
	var out: Dictionary = {"changed": false, "added": [], "removed": [], "cells_added": PackedInt32Array(),
		"cells_removed": PackedInt32Array(), "touched": [], "improvable": []}
	# Measured again and the same, circle for circle (a visibility flip, a second signal): nothing to do.
	var before: Array = _order.get(key, [])
	if before.size() == circles.size():
		var same: bool = true
		for i: int in circles.size():
			if (before[i] as Array)[0] != (circles[i] as Array)[0] or float((before[i] as Array)[1]) != float((circles[i] as Array)[1]):
				same = false
				break
		if same:
			return out
	var old: Dictionary = _groups.get(key, {})
	var now: Dictionary = {}
	for ob: Array in circles:
		now[_sig(ob)] = ob
	var added: Array = []
	var removed: Array = []
	for s: String in now:
		if not old.has(s):
			added.append(now[s])
	for s: String in old:
		if not now.has(s):
			removed.append(old[s])
	out["added"] = added
	out["removed"] = removed
	if circles.is_empty():
		_groups.erase(key)
		_order.erase(key)
	else:
		_groups[key] = now
		_order[key] = circles
	if added.is_empty() and removed.is_empty():
		return out
	out["changed"] = true
	version += 1
	var was: Dictionary = {}  # every cell this change can flip -> blocked before it
	for ob: Array in added + removed:
		for c: int in _cells_of(ob):
			if not was.has(c):
				was[c] = blocked.has(c)
	for ob: Array in added:
		for c: int in _cells_of(ob):
			blocked[c] = int(blocked.get(c, 0)) + 1
	for ob: Array in removed:
		for c: int in _cells_of(ob):
			var n: int = int(blocked.get(c, 0)) - 1
			if n <= 0:
				blocked.erase(c)
			else:
				blocked[c] = n
	var net_on := PackedInt32Array()
	var net_off := PackedInt32Array()
	for c: int in was:
		if blocked.has(c) != bool(was[c]):
			if bool(was[c]):
				net_off.append(c)
			else:
				net_on.append(c)
	out["cells_added"] = net_on
	out["cells_removed"] = net_off
	out["touched"] = _touched(added)
	out["improvable"] = _near(removed)
	for id: Variant in out["touched"]:
		if not _queue.has(id):
			_queue.append(id)
	_queue.sort_custom(func(a: Variant, b: Variant) -> bool: return float(_impact.get(a, INF)) < float(_impact.get(b, INF)))
	return out


func _cells_of(ob: Array) -> PackedInt32Array:
	var s: String = _sig(ob)
	if not _cells.has(s):
		if _cells.size() > 20000:
			_cells.clear()
		_cells[s] = SphereObstacles.blocked_cells(grid, [ob], margin_m)
	return _cells[s]


## Every circle of the groups within `range_m` of `near` (unit dir), in group order: the list
## SphereSwarm.obstacles takes.
func circles_near(near: Vector3, range_m: float) -> Array:
	var out: Array = []
	for key: Variant in _order:
		var list: Array = _order[key]
		if not list.is_empty() and near.angle_to((list[0] as Array)[0]) * radius <= range_m:
			out.append_array(list)
	return out


# --- Routes in flight -------------------------------------------------------------------------

## A robot `id` is driving from `from` along `path` (unit dirs). Call again when it replans.
func hold(id: Variant, from: Vector3, path: Array, body_m: float) -> void:
	var cap: Vector3 = from
	for wp: Vector3 in path:
		cap += wp
	cap = cap.normalized()
	var reach: float = cap.angle_to(from)
	for wp: Vector3 in path:
		reach = maxf(reach, cap.angle_to(wp))
	_routes[id] = {"from": from, "path": path.duplicate(), "body": body_m, "cap": cap, "cap_m": reach * radius}
	_queue.erase(id)
	_impact.erase(id)


## The robot is now at `at` with `left` waypoints still ahead of it (cheap, as often as wanted).
func advance(id: Variant, at: Vector3, left: int) -> void:
	var r: Variant = _routes.get(id)
	if r == null:
		return
	var path: Array = r["path"]
	r["from"] = at
	if left < path.size():
		r["path"] = path.slice(path.size() - left)


func release(id: Variant) -> void:
	_routes.erase(id)
	_queue.erase(id)
	_impact.erase(id)


func held() -> int:
	return _routes.size()


## Ids still waiting for a replan, nearest impact first.
func waiting() -> Array:
	return _queue.duplicate()


## Metres `id` can still drive before its route cuts a wall added since it was planned (INF: none).
func metres_to_impact(id: Variant) -> float:
	return float(_impact.get(id, INF))


## True when `id` waits for a replan and its new wall is nearer than `stop_m`: hold it still
## this tick so the change cannot be driven through before its turn comes.
func must_wait(id: Variant, at: Vector3, stop_m: float) -> bool:
	if not _queue.has(id):
		return false
	var r: Dictionary = _routes[id]
	var gone: float = (r["from"] as Vector3).angle_to(at) * radius
	return float(_impact.get(id, INF)) - gone <= stop_m


## Replans at most `budget` waiting robots, nearest impact first: `replan.call(id)` must call
## hold() with the new route (or release()). Returns how many are still waiting.
func drain(budget: int, replan: Callable) -> int:
	var n: int = mini(budget, _queue.size())
	for i: int in n:
		var id: Variant = _queue[0]
		_queue.remove_at(0)
		_impact.erase(id)
		replan.call(id)
	return _queue.size()


func _touched(added: Array) -> Array:
	var out: Array = []
	if added.is_empty():
		return out
	for id: Variant in _routes:
		var r: Dictionary = _routes[id]
		var need: float = float(r["body"]) + TOUCH_M
		var cap: Vector3 = r["cap"]
		var cap_m: float = float(r["cap_m"])
		var close: Array = []
		for ob: Array in added:
			if cap.angle_to(ob[0]) * radius <= cap_m + float(ob[1]) + need:
				close.append(ob)
		if close.is_empty():
			continue
		var at: Vector3 = r["from"]
		var gone: float = 0.0
		for wp: Vector3 in r["path"]:
			if SphereObstacles.swept_clearance(at, wp, close, radius) < need:
				var hit: float = gone + _first_hit(at, wp, close, need)
				if hit < float(_impact.get(id, INF)):
					_impact[id] = hit
				out.append(id)
				break
			gone += at.angle_to(wp) * radius
			at = wp
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return float(_impact.get(a, INF)) < float(_impact.get(b, INF)))
	return out


## Metres along the leg a -> b to where it first comes within `need` of a circle (halving).
func _first_hit(a: Vector3, b: Vector3, close: Array, need: float) -> float:
	var len_m: float = a.angle_to(b) * radius
	var lo: float = 0.0
	var hi: float = 1.0
	for i: int in 12:
		var mid: float = (lo + hi) * 0.5
		if SphereObstacles.swept_clearance(a, a.slerp(b, mid).normalized(), close, radius) < need:
			hi = mid
		else:
			lo = mid
	return lo * len_m


func _near(removed: Array) -> Array:
	var out: Array = []
	if removed.is_empty():
		return out
	for id: Variant in _routes:
		var r: Dictionary = _routes[id]
		if (r["path"] as Array).size() < 2:
			continue  # a straight run cannot get shorter
		var cap: Vector3 = r["cap"]
		var close: Array = []
		for ob: Array in removed:
			if cap.angle_to(ob[0]) * radius <= float(r["cap_m"]) + float(ob[1]) + NEAR_REMOVED_M:
				close.append(ob)
		if not close.is_empty() and SphereObstacles.path_clearance(r["from"], r["path"], close, radius) < float(r["body"]) + NEAR_REMOVED_M:
			out.append(id)
	return out

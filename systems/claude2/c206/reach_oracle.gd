extends RefCounted
## Claude 2 C206-C210 (docs/claude2/C206.md): an independent reachability oracle for junk pieces,
## built from Lumi's ACTUAL motor dimensions (read off the live Patch node and its SphereMotor, not
## from the audits' own constants: TargetReach probes a 0.9 x 0.7 x 0.9 box at tan 32 deg, JumpReach
## a 0.45 m x 0.90 m cylinder; the motor's body is a 0.5 m x 0.95 m cylinder riding 0.25 m up and it
## slides back above 42 deg).
##
## Model (one support level per node, on a `step` m grid in the tangent frame of an anchor):
##   support(q)  the highest solid top under his body there (5 rays down from just above head
##               height; the ground is 0), or blocked: water without Hover Jets, a ray that starts
##               inside something, or his cylinder does not fit standing on that top.
##   edge a->b   4-neighbours; allowed when the terrain rise is under tan(max_slope) and the support
##               step up is <= max_step (WALK) or <= hop height + body lift (HOP). Any drop is allowed.
##   reach(p)    a piece at p can be taken from a node within scoop_ahead + scoop_reach of it (level
##               distance) and 2.5 m of it in height (SphereField.find_scoop_target_sized's band),
##               when some forward path joins that node to open ground `escape_m` from p.
## Junk heaps (PhysLayers.MOUND), bales, robots and Lumi are not walls here (they go or move).
## Without a physics space (`space == null`) building footprints stand in for walls (the cold,
## analytic mode used far from Lumi, where no collider is loaded).
## No class_name on purpose (new files must not touch the global class cache).

enum { WALK, HOP }
const ESC := 1
const NOT := 2
const BLOCKED := -1.0

var step: float = 0.5
var escape_m: float = 26.0
var max_nodes: int = 20000
var hover: bool = false

## Motor dimensions (defaults = the pinned base's values; from_patch() reads the live ones).
var body_r: float = 0.5
var body_h: float = 0.95
var body_lift: float = 0.25
var max_step: float = 0.45
var hop_h: float = 0.6
var max_slope: float = deg_to_rad(42.0)
var scoop_reach: float = 2.4
var scoop_ahead: float = 0.25
var scoop_up: float = 0.2
var scoop_band: float = 2.5
var body_mask: int = 1 | 4 | 32

## World access.
var R: float = 1840.0
var space: PhysicsDirectSpaceState3D
var ground_fn: Callable    # (dir) -> Vector3 ground point
var water_fn: Callable     # (dir) -> bool
var building_fn: Callable  # (dir) -> bool (used only without a space)
## The globe's ground: a body at the planet's centre whose shapes sit there too (the streamer's
## chunks). HexLeftovers.is_terrain asks only where the BODY is, which also takes Hinterland's
## "Colliders" body for ground (it sits at the centre, its boxes out on the surface): not here.
var is_terrain_fn: Callable = func(o: Object) -> bool:
	if not (o is Node3D):
		return false
	if (o as Node).is_in_group("ground"):
		return true
	if (o as Node3D).global_position.length() >= 100.0:
		return false
	for ch: Node in (o as Node).get_children():
		if ch is CollisionShape3D or ch is CollisionPolygon3D:
			return (ch as Node3D).global_position.length() < 100.0
	return true

var queries: int = 0
var trace: bool = false
var last_path: Array[Vector2i] = []  # with `trace`: the last way in found (open ground first)
var shut_nodes: int = 0              # nodes of the closed pockets met since it was last zeroed
var nodes_made: int = 0
var last: Dictionary = {}

var _d0 := Vector3.UP
var _f := Basis()
var _sup: Dictionary = {}   # Vector2i -> support height or BLOCKED
var _hgt: Dictionary = {}   # Vector2i -> terrain height (ground radius)
var _memo: Array = [{}, {}]  # per mode: Vector2i -> ESC / NOT
var _q: PhysicsShapeQueryParameters3D
var _ray: PhysicsRayQueryParameters3D
const NB: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## The dimensions the motor really uses, off a live Patch on a round planet.
func from_patch(p: Node) -> Dictionary:
	var cs: CollisionShape3D = p.get("_shape")
	if cs and cs.shape is CylinderShape3D:
		body_r = (cs.shape as CylinderShape3D).radius
		body_h = (cs.shape as CylinderShape3D).height
		body_lift = cs.position.y - body_h * 0.5
	var m: RefCounted = p.get("sphere_motor")
	if m:
		max_step = float(m.get("max_step"))
		hop_h = float(m.call("hop_height"))
		max_slope = float(m.get("max_slope"))
	if p.has_method("stat"):
		scoop_reach = float(p.call("stat", "scoop_reach"))
	scoop_ahead = float(p.get_script().get_script_constant_map().get("SCOOP_AHEAD", scoop_ahead))
	body_mask = int(p.get("collision_mask"))
	if p.has_method("can_hover_water"):
		hover = bool(p.call("can_hover_water"))
	return dims()


func dims() -> Dictionary:
	return {"body_r": body_r, "body_h": body_h, "body_lift": body_lift, "max_step": max_step, "hop_h": hop_h,
		"hop_reach": hop_h + body_lift, "max_slope_deg": rad_to_deg(max_slope), "scoop_reach": scoop_reach,
		"scoop_ahead": scoop_ahead, "scoop_band": scoop_band, "body_mask": body_mask, "hover": hover}


## For a globe field (SphereField + SphereTerrain + YardKeepOut), as TargetReach.for_field.
func use_field(field: Object, p_space: PhysicsDirectSpaceState3D) -> void:
	var terrain: Object = field.get("terrain")
	R = float(terrain.get("R"))
	space = p_space
	ground_fn = func(d: Vector3) -> Vector3: return terrain.call("ground", d)
	var grid: Object = field.get("grid")
	water_fn = func(d: Vector3) -> bool:
		var c: int = grid.call("cell_at", d)
		return c < 0 or bool(field.call("is_water", c))
	var kc: Callable = field.get("keep_out")
	var ko: Object = kc.get_object() if kc.is_valid() else null
	building_fn = (func(d: Vector3) -> bool: return bool(ko.call("in_building", d))) if ko and ko.has_method("in_building") else Callable()


## For a bare SphereSurface (tests): flat ground, no water.
func use_surface(surface: Object, p_space: PhysicsDirectSpaceState3D) -> void:
	R = float(surface.get("radius"))
	space = p_space
	ground_fn = func(d: Vector3) -> Vector3: return surface.call("ground", d)
	water_fn = Callable()
	building_fn = Callable()


## A new tangent grid round `dir` (clears every cache).
func set_anchor(dir: Vector3, p_step: float = -1.0) -> void:
	if p_step > 0.0:
		step = p_step
	_d0 = dir.normalized()
	_f = SphereGrid.frame(_d0)
	_sup.clear()
	_hgt.clear()
	_memo = [{}, {}]


func dir_of(q: Vector2i) -> Vector3:
	return (_d0 * R + (_f.x * q.x + _f.z * q.y) * step).normalized()


func node_of(p: Vector3) -> Vector2i:
	var d: Vector3 = p.normalized()
	var t: Vector3 = d * (R / maxf(d.dot(_d0), 0.01)) - _d0 * R
	return Vector2i(roundi(t.dot(_f.x) / step), roundi(t.dot(_f.z) / step))


func _solid_hit(co: Object) -> bool:
	if not (co is CollisionObject3D):
		return false
	var o: CollisionObject3D = co
	if is_terrain_fn.call(o) or (o.collision_layer & PhysLayers.MOUND) != 0 or o is CharacterBody3D or o is RigidBody3D:
		return false
	return true


## Highest solid top (m above the ground) on the ray down at ground point g; -2 = the ray starts
## inside something; 0 = nothing but ground.
func _top(g: Vector3, u: Vector3) -> float:
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.new()
		_ray.hit_from_inside = true
	var top: float = body_lift + body_h + 0.3
	_ray.collision_mask = body_mask
	_ray.from = g + u * top
	_ray.to = g - u * 0.3
	var ex: Array[RID] = []
	for t: int in 6:
		_ray.exclude = ex
		queries += 1
		var hit: Dictionary = space.intersect_ray(_ray)
		if hit.is_empty():
			return 0.0
		if not _solid_hit(hit.get("collider")):
			ex.append(hit["rid"])
			continue
		var h: float = ((hit["position"] as Vector3) - g).dot(u)
		if h >= top - 0.005:
			return -2.0
		# A ray that meets a SIDE face (the radial up leans a few mm against a world-upright wall,
		# so a ray grazing a face enters it part way down) has found no top to stand on: it is in
		# the wall. Without this a 0.90 m wall grew a phantom 0.7 m ledge and was "hopped".
		if (hit["normal"] as Vector3).dot(u) < 0.5:
			return -2.0
		return maxf(h, 0.0)
	return 0.0


func _fits(g: Vector3, u: Vector3, s: float) -> bool:
	if _q == null:
		_q = PhysicsShapeQueryParameters3D.new()
		_q.margin = 0.0
	if _q.shape == null or (_q.shape as CylinderShape3D).radius != body_r or (_q.shape as CylinderShape3D).height != body_h:
		var cyl := CylinderShape3D.new()
		cyl.radius = body_r
		cyl.height = body_h
		_q.shape = cyl
	_q.collision_mask = body_mask
	_q.transform = Transform3D(SphereGrid.frame(u), g + u * (s + body_lift + body_h * 0.5 + 0.02))
	queries += 1
	for hit: Dictionary in space.intersect_shape(_q, 12):
		if _solid_hit(hit.get("collider")):
			return false
	return true


## What he stands on at node q (m above the ground), or BLOCKED.
func support(q: Vector2i) -> float:
	var v: Variant = _sup.get(q)
	if v != null:
		return v
	nodes_made += 1
	var d: Vector3 = dir_of(q)
	var s: float = 0.0
	if water_fn.is_valid() and not hover and bool(water_fn.call(d)):
		s = BLOCKED
	elif space == null:
		if building_fn.is_valid() and bool(building_fn.call(d)):
			s = BLOCKED
	else:
		var g: Vector3 = ground_fn.call(d)
		var fr: Basis = SphereGrid.frame(d)
		var k: float = body_r * 0.7
		for o: Vector3 in [Vector3.ZERO, fr.x * k, -fr.x * k, fr.z * k, -fr.z * k]:
			var t: float = _top(g + o, d)
			if t < -1.0:
				s = BLOCKED
				break
			s = maxf(s, t)
		if s >= 0.0 and not _fits(g, d, s):
			s = BLOCKED
	_sup[q] = s
	return s


func _height(q: Vector2i) -> float:
	var v: Variant = _hgt.get(q)
	if v != null:
		return v
	var h: float = (ground_fn.call(dir_of(q)) as Vector3).length()
	_hgt[q] = h
	return h


## Whether the motor can move a -> b (neighbours) in `mode`.
func edge(a: Vector2i, b: Vector2i, mode: int) -> bool:
	var sa: float = support(a)
	var sb: float = support(b)
	if sa < 0.0 or sb < 0.0:
		return false
	if (_height(b) - _height(a)) / step > tan(max_slope):
		return false
	return sb - sa <= (max_step if mode == WALK else hop_h + body_lift) + 0.001


## Whether open ground reaches node v in `mode` (a backward search from v to `escape_m` from
## `from`; memoised, so a neighbourhood costs each node once).
func escapes(v: Vector2i, from: Vector2i, mode: int) -> bool:
	var memo: Dictionary = _memo[mode]
	var mv: Variant = memo.get(v)
	if mv != null:
		return int(mv) == ESC
	if support(v) < 0.0:
		memo[v] = NOT
		return false
	var lim: float = escape_m / step
	var lim2: float = lim * lim
	var parent: Dictionary = {v: v}
	var stack: Array[Vector2i] = [v]
	var n: int = 0
	var out: Variant = null
	while not stack.is_empty():
		var at: Vector2i = stack.pop_back()
		n += 1
		var dq: Vector2i = at - from
		if float(dq.x * dq.x + dq.y * dq.y) >= lim2 or int(memo.get(at, 0)) == ESC or n >= max_nodes:
			out = at
			break
		var nxt: Array[Vector2i] = []
		for o: Vector2i in NB:
			var w: Vector2i = at + o
			if parent.has(w) or int(memo.get(w, 0)) == NOT:
				continue
			if edge(w, at, mode):
				parent[w] = at
				nxt.append(w)
		nxt.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - from).length_squared() < (b - from).length_squared())
		stack.append_array(nxt)
	last = {"nodes": n, "capped": n >= max_nodes}
	if out == null:
		shut_nodes += parent.size()
		for w: Vector2i in parent:  # each of these leads to v, so open ground reaches none of them
			memo[w] = NOT
		return false
	var c: Vector2i = out
	if trace:
		last_path.clear()
	while true:  # the way in: every node on it is reached from outside
		memo[c] = ESC
		if trace:
			last_path.append(c)
		if c == v:
			break
		c = parent[c]
	return true


## Nodes he could take a piece at p from (nearest first), whatever leads to them.
func stand_nodes(p: Vector3) -> Array[Vector2i]:
	var c: Vector2i = node_of(p)
	var d: Vector3 = p.normalized()
	var reach: float = scoop_reach + scoop_ahead
	var k: int = ceili(reach / step)
	var out: Array[Vector2i] = []
	var pr: float = p.length()
	for zi: int in range(-k, k + 1):
		for xi: int in range(-k, k + 1):
			var q := Vector2i(c.x + xi, c.y + zi)
			var qd: Vector3 = dir_of(q)
			if (qd * R).distance_to(d * R) > reach:
				continue
			var s: float = support(q)
			if s < 0.0:
				continue
			if absf(pr - (_height(q) + s + scoop_up)) > scoop_band:
				continue
			out.append(q)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - c).length_squared() < (b - c).length_squared())
	return out


var _offs: Array[Vector2i] = []
var _offs_step: float = -1.0


## Node offsets within the scoop's reach, nearest first.
func _offsets() -> Array[Vector2i]:
	if _offs_step == step:
		return _offs
	_offs_step = step
	_offs = []
	var k: int = ceili((scoop_reach + scoop_ahead) / step) + 1
	for zi: int in range(-k, k + 1):
		for xi: int in range(-k, k + 1):
			_offs.append(Vector2i(xi, zi))
	_offs.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	return _offs


## {"v": "walk" | "hop" | "none", "why": "" | "no_stand" | "shut", "stand": node, "stands": n}
## Nearest stand first, and it stops at the first one that open ground reaches on foot, so a piece
## on open ground costs a few nodes. "stands" (how many he could take it from) only when none led out.
func reach(p: Vector3) -> Dictionary:
	var c: Vector2i = node_of(p)
	var d: Vector3 = p.normalized()
	var lim: float = scoop_reach + scoop_ahead
	var pr: float = p.length()
	var cand: Array[Vector2i] = []
	for o: Vector2i in _offsets():
		var q: Vector2i = c + o
		if (dir_of(q) * R).distance_to(d * R) > lim:
			continue
		var s: float = support(q)
		if s < 0.0:
			continue
		if absf(pr - (_height(q) + s + scoop_up)) > scoop_band:
			continue
		if escapes(q, c, WALK):
			return {"v": "walk", "why": "", "stand": q}
		cand.append(q)
	if cand.is_empty():
		return {"v": "none", "why": "no_stand", "stands": 0}
	if space != null:  # without colliders every support is the ground: a hop adds nothing
		for q: Vector2i in cand:
			if escapes(q, c, HOP):
				return {"v": "hop", "why": "", "stand": q}
	return {"v": "none", "why": "shut", "stands": cand.size()}


## C208: reach() with the tool's line of sight: the nearest stand that open ground reaches (on foot
## first, then with a hop) AND has a clear straight line from the scoop to the piece. {} when the
## piece cannot be reached at all; else {"v", "stand", "clear": bool, "tried": n, "block": los() of
## the nearest reachable stand when none is clear}.
func reach_los(p: Vector3) -> Dictionary:
	var c: Vector2i = node_of(p)
	var d: Vector3 = p.normalized()
	var lim: float = scoop_reach + scoop_ahead
	var pr: float = p.length()
	var first: Dictionary = {}
	var tried: int = 0
	for mode: int in [WALK, HOP]:
		for o: Vector2i in _offsets():
			var q: Vector2i = c + o
			if (dir_of(q) * R).distance_to(d * R) > lim:
				continue
			var s: float = support(q)
			if s < 0.0 or absf(pr - (_height(q) + s + scoop_up)) > scoop_band:
				continue
			if mode == HOP and escapes(q, c, WALK):
				continue
			if not escapes(q, c, mode):
				continue
			tried += 1
			var hit: Dictionary = los(q, p)
			if hit.is_empty():
				return {"v": "walk" if mode == WALK else "hop", "stand": q, "clear": true, "tried": tried}
			if first.is_empty():
				first = {"v": "walk" if mode == WALK else "hop", "stand": q, "clear": false, "block": hit}
	if not first.is_empty():
		first["tried"] = tried
	return first


## reach(), then again on finer grids before a piece is called unreachable (a 0.5 m grid misses a
## doorway that is wide enough but lies between two rows of nodes).
func reach_refined(p: Vector3, steps: Array = [0.5, 0.25, 0.125]) -> Dictionary:
	var keep: float = step
	var anchor: Vector3 = _d0
	var r: Dictionary = {}
	for s: float in steps:
		if s != step:
			set_anchor(anchor, s)
		r = reach(p)
		r["step"] = s
		if str(r["v"]) != "none":
			break
	if step != keep:
		set_anchor(anchor, keep)
	return r


## Scoop origin when he stands on node q.
func scoop_origin(q: Vector2i) -> Vector3:
	var d: Vector3 = dir_of(q)
	return (ground_fn.call(d) as Vector3) + d * (maxf(support(q), 0.0) + scoop_up)


## Straight line from the scoop at node q to the piece at p: {} when clear, else the first solid
## thing in the way: {"who": path, "top": its top above the ground there (m, capped), "jumpable": bool}.
func los(q: Vector2i, p: Vector3) -> Dictionary:
	if space == null:
		return {}
	var from: Vector3 = scoop_origin(q)
	var to: Vector3 = p + p.normalized() * 0.05
	var rq := PhysicsRayQueryParameters3D.create(from, to, body_mask)
	rq.hit_from_inside = true
	var ex: Array[RID] = []
	for t: int in 6:
		rq.exclude = ex
		queries += 1
		var hit: Dictionary = space.intersect_ray(rq)
		if hit.is_empty():
			return {}
		if not _solid_hit(hit.get("collider")):
			ex.append(hit["rid"])
			continue
		var hp: Vector3 = (hit["position"] as Vector3) + (to - from).normalized() * 0.03
		var u: Vector3 = hp.normalized()
		var g: Vector3 = ground_fn.call(u)
		var top: float = 3.0
		var dq := PhysicsRayQueryParameters3D.create(g + u * 3.0, g - u * 0.2, body_mask)
		dq.hit_from_inside = true
		var ex2: Array[RID] = []
		for t2: int in 6:
			dq.exclude = ex2
			var h2: Dictionary = space.intersect_ray(dq)
			if h2.is_empty():
				top = 0.0
				break
			if not _solid_hit(h2.get("collider")):
				ex2.append(h2["rid"])
				continue
			top = ((h2["position"] as Vector3) - g).dot(u)
			break
		return {"who": describe(hit.get("collider")), "top": top, "jumpable": top <= hop_h + body_lift + 0.001,
			"dist": from.distance_to(hit["position"])}
	return {}


static func describe(o: Object) -> String:
	if not (o is Node):
		return str(o)
	var n: Node = o
	var parts: PackedStringArray = []
	while n and parts.size() < 4:
		parts.insert(0, str(n.name))
		n = n.get_parent()
	return "/".join(parts)


## A text map (rows north to south) of the nodes within half_m of p. Legend:
##   # blocked   . standable, reached on foot   h reached only with a hop   ! standable, cut off
##   ~ water     0-9 on a top that many tenths of a metre up (reached)   P the piece
func map(p: Vector3, half_m: float = 8.0) -> String:
	var c: Vector2i = node_of(p)
	var k: int = int(half_m / step)
	var rows: PackedStringArray = []
	for zi: int in range(-k, k + 1):
		var row: String = ""
		for xi: int in range(-k, k + 1):
			var q := Vector2i(c.x + xi, c.y + zi)
			if xi == 0 and zi == 0:
				row += "P"
				continue
			var s: float = support(q)
			if s < 0.0:
				row += "~" if water_fn.is_valid() and not hover and bool(water_fn.call(dir_of(q))) else "#"
			elif escapes(q, c, WALK):
				row += "." if s < 0.05 else str(clampi(roundi(s * 10.0), 1, 9))
			elif escapes(q, c, HOP):
				row += "h"
			else:
				row += "!"
		rows.append(row)
	return "\n".join(rows)

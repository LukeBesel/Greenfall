extends Node
## Where a wake act may put things: the high ledges of a base's landmark, the roofs and posts round
## it, and whether a rope hangs free between two of them. Read from what stands there, so it holds
## for any landmark on any planet. Place it under the act, await scan(), then ask.
## Everything is in `frame`: the ground under the landmark's top, y up, -z to the rocket pad. The
## answers are the same each time for the same base, so what hung there hangs there after a load.

const SLICE_US: int = 2500
const MOST_HIGH: float = 34.0    # a landmark taller than this is used up to here
const NEAR_M: float = 6.0
const FAR_M: float = 30.0
const LOW_M: float = 2.6         # an anchor's least height over the ground
const SKIN_M: float = 14.0        # the landmark's faces are kept this far from its axis
const PAD_CLEAR_M: float = 9.0
const HEAD_ROOM_M: float = 3.3   # a rope's least height over the ground
const SOFT: Array[String] = ["tree", "leaf", "leaves", "crown", "bush", "shrub", "plant", "canopy", "smoke", "steam", "flag", "fauna", "junk", "glow", "beam"]

var act: WakeAct
var frame := Transform3D.IDENTITY
var inv := Transform3D.IDENTITY
var high: float = 10.0               # the used height of the landmark
var ledges := PackedVector3Array()   # up-facing places on the landmark's upper part, highest first
var anchors: Array[Dictionary] = []  # {"at", "kind": "roof" / "post"}, unsorted
var reach: float = 3.0               # how far from its axis the landmark's upper part goes
var _skin: TriangleMesh              # the landmark's own faces, in frame
var _task: int = -1
var _spins: Array[Dictionary] = []   # {"at", "axis", "r", "half"}: what each turning part sweeps
var _pad := Vector3.ZERO
var longest_ms: float = 0.0
var _t0: int = 0
var _space: PhysicsDirectSpaceState3D


func scan(p_act: WakeAct, want_anchors: bool = true) -> void:
	act = p_act
	var u: Vector3 = act.top.normalized()
	var base: Vector3 = _land(act.top)
	frame = act.facing(base, act.pad())
	inv = frame.affine_inverse()
	high = clampf((act.top - base).dot(u), 3.0, MOST_HIGH)
	_pad = inv * act.pad()
	_space = act.get_world_3d().direct_space_state
	_t0 = Time.get_ticks_usec()
	await _read_landmark()
	if want_anchors:
		await _read_round()


func _breath() -> void:
	var us: int = Time.get_ticks_usec() - _t0
	if us > SLICE_US:
		longest_ms = maxf(longest_ms, us * 0.001)
		await StoryScene.frame(self)  # ends with this node, when the base goes in the middle of it
		_t0 = Time.get_ticks_usec()


# --- The landmark ---------------------------------------------------------------------------------

func _content() -> Node:
	var p: SitePrefab = act.purpose.sm.prefab(act.site)
	return p.content if p and p.content else null


static func _soft(n: String) -> bool:
	var low: String = n.to_lower()
	for s: String in SOFT:
		if s in low:
			return true
	return false


func _read_landmark() -> void:
	var root: Node = _content()
	if root == null:
		return
	var skins: Array[Array] = []   # [arrays, mesh -> frame]
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		if not is_instance_valid(n):
			continue
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.name == "Spin" or str(mi.name).begins_with("Asleep"):
			continue
		if _turning(mi, root) != null:
			continue  # never the same twice: what it sweeps is kept clear instead
		var xf: Transform3D = inv * mi.global_transform
		var box: AABB = xf * mi.mesh.get_aabb()
		if box.end.y < high * 0.45 or box.position.x > 1.5 or box.end.x < -1.5 or box.position.z > 1.5 or box.end.z < -1.5 or _soft(str(mi.name)):
			continue
		for si: int in mi.mesh.get_surface_count():
			if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			skins.append([mi.mesh.surface_get_arrays(si), xf])
			await _breath()
			if not is_instance_valid(mi):
				break
	_read_spin(root)
	if skins.is_empty():
		return
	# A whole yard can be one mesh: sorting its faces is a worker's job.
	_task = WorkerThreadPool.add_task(_sort.bind(skins), false, "wake spots")
	while not WorkerThreadPool.is_task_completed(_task):
		await StoryScene.frame(self)
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_t0 = Time.get_ticks_usec()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## On a worker thread: the landmark's faces, and the ledges among them.
func _sort(skins: Array[Array]) -> void:
	var faces := PackedVector3Array()
	var found: Dictionary = {}   # a 0.4 m cell -> the highest ledge in it
	var wide: float = clampf(high * 0.6, 3.5, 9.0)
	var low: float = high * 0.15
	for skin: Array in skins:
		var arr: Array = skin[0]
		var xf: Transform3D = skin[1]
		if arr.size() <= Mesh.ARRAY_INDEX or not (arr[Mesh.ARRAY_NORMAL] is PackedVector3Array):
			continue
		var v: PackedVector3Array = xf * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var nn: PackedVector3Array = Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		for i: int in v.size():
			var q: Vector3 = v[i]
			if q.y > high * 0.45 and nn[i].y > 0.85 and absf(q.x) < wide and absf(q.z) < wide and q.y < high + 2.0:
				var key := Vector3i(roundi(q.x * 2.5), roundi(q.y * 1.5), roundi(q.z * 2.5))
				if not found.has(key) or (found[key] as Vector3).y < q.y:
					found[key] = q
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array(range(v.size()))
		for i: int in range(0, idx.size() - 2, 3):
			var a: Vector3 = v[idx[i]]
			var b: Vector3 = v[idx[i + 1]]
			var c: Vector3 = v[idx[i + 2]]
			if maxf(a.y, maxf(b.y, c.y)) < low or minf(absf(a.x), minf(absf(b.x), absf(c.x))) > SKIN_M or minf(absf(a.z), minf(absf(b.z), absf(c.z))) > SKIN_M:
				continue
			faces.append(a)
			faces.append(b)
			faces.append(c)
	if not faces.is_empty():
		var tris := TriangleMesh.new()
		if tris.create_from_faces(faces):
			_skin = tris
	var all: Array = found.values()
	all.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.y > b.y if absf(a.y - b.y) > 0.01 else (a.x > b.x if absf(a.x - b.x) > 0.01 else a.z > b.z))
	for q: Vector3 in all:
		if ledges.size() >= 220:
			break
		if not _swept(q) and clear_way(q + Vector3(0, 1.0, 0), q + Vector3(0, 0.08, 0), false):
			ledges.append(q)
			reach = maxf(reach, Vector2(q.x, q.z).length())


func _read_spin(root: Node) -> void:
	for n: Node in root.find_children("*", "HubLandmarkNode", true, false):
		var lm := n as HubLandmarkNode
		if lm == null or lm.data == null or lm.data.spin_mesh == null or (inv * lm.global_position).slide(Vector3.UP).length() > 6.0:
			continue
		var d: HubLandmarks.Data = lm.data
		var xf: Transform3D = inv * lm.global_transform
		var bb: AABB = d.spin_mesh.get_aabb()
		var r: float = 0.0
		var half: float = 0.0
		for k: int in 8:
			var c: Vector3 = bb.get_endpoint(k)
			half = maxf(half, absf(c.dot(d.spin_axis)))
			r = maxf(r, c.slide(d.spin_axis).length())
		if d.gondola_n > 0:
			r = maxf(r, d.gondola_r + 2.2)
			half = maxf(half, 1.6)
		# A box's corner lies beyond a round thing's rim.
		_spins.append({"at": xf * d.spin_at, "axis": (xf.basis * d.spin_axis).normalized(), "r": r * (0.78 if absf(d.spin_axis.y) < 0.5 else 1.0) + 0.3, "half": half + 0.35})
	# Wheels and rotors that turn by themselves.
	for n: Node in root.find_children("*", "Node3D", true, false):
		if not _turns(n) or not (n as Node3D).is_visible_in_tree():
			continue
		var hub := n as Node3D
		var axis: Vector3 = (n as OchreMotion).axis.normalized() if n is OchreMotion else Vector3.FORWARD
		var back: Transform3D = hub.global_transform.affine_inverse()
		var r: float = 0.0
		var half: float = 0.0
		for m: Node in hub.find_children("*", "MeshInstance3D", true, false):
			var part := m as MeshInstance3D
			if part.mesh == null:
				continue
			var bb: AABB = part.mesh.get_aabb()
			for k: int in 8:
				var c: Vector3 = (back * part.global_transform) * bb.get_endpoint(k)
				half = maxf(half, absf(c.dot(axis)))
				r = maxf(r, c.slide(axis).length())
		var xf: Transform3D = inv * hub.global_transform
		var size: float = xf.basis.x.length()
		if r > 0.0:
			_spins.append({"at": xf.origin, "axis": (xf.basis * axis).normalized(), "r": r * 0.78 * size + 0.3, "half": half * size + 0.35})


static func _turns(n: Node) -> bool:
	return n is OchreMotion and (n as OchreMotion).mode == OchreMotion.Mode.SPIN or n is AnvilRotor


## The turning part a mesh belongs to, or null.
func _turning(n: Node, root: Node) -> Node:
	while n != null and n != root:
		if _turns(n):
			return n
		n = n.get_parent()
	return null


## Inside what the turning part sweeps.
func _swept(q: Vector3) -> bool:
	for w: Dictionary in _spins:
		var d: Vector3 = q - (w["at"] as Vector3)
		var ax: Vector3 = w["axis"]
		if absf(d.dot(ax)) < float(w["half"]) and d.slide(ax).length() < float(w["r"]):
			return true
	return false


## Nothing solid between two points: the landmark's own faces, and with `world` what has a body.
func clear_way(a: Vector3, b: Vector3, world: bool = true) -> bool:
	if _skin and not _skin.intersect_segment(a, b).is_empty():
		return false
	if world:
		var q := PhysicsRayQueryParameters3D.create(frame * a, frame * b, PhysLayers.SOLID)
		return _space.intersect_ray(q).is_empty()
	return true


## Ledges a rope toward `to` can start from: high, and on that side of the landmark, best first.
func starts(to: Vector3, n: int = 7) -> Array[Vector3]:
	var dir: Vector3 = Vector3(to.x, 0, to.z).normalized()
	var peak: float = ledges[0].y if not ledges.is_empty() else high
	var order: Array = []
	for q: Vector3 in ledges:
		if q.y > peak * 0.55:
			order.append([q.y + Vector3(q.x, 0, q.z).dot(dir) * 1.3, q])
	order.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var out: Array[Vector3] = []
	for o: Array in order:
		if out.size() < n and out.all(func(q: Vector3) -> bool: return q.distance_to(o[1]) > 1.1):
			out.append(o[1])
	return out


## Up to n ledges to sit on, `apart` metres from each other, the high ones and those on the side of
## `toward` (frame) first.
func seats(n: int, apart: float, toward: Vector3, rng: RandomNumberGenerator) -> Array[Vector3]:
	var side: Vector3 = Vector3(toward.x, 0, toward.z).normalized()
	var order: Array = []
	for q: Vector3 in ledges:
		order.append([q.y / maxf(high, 1.0) + 0.05 * Vector3(q.x, 0, q.z).dot(side) + rng.randf() * 0.35, q])
	order.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var out: Array[Vector3] = []
	for o: Array in order:
		if out.size() >= n:
			break
		var ok: bool = true
		for q: Vector3 in out:
			ok = ok and q.distance_to(o[1]) >= apart
		if ok:
			out.append(o[1])
	return out


# --- What stands round it -------------------------------------------------------------------------

## The land under a world point; over water, its surface.
func _land(p: Vector3) -> Vector3:
	var field: SphereField = act.world.get("field") as SphereField
	if field == null or field.terrain == null:
		return p.slide(act.up) + act.up * act.foot.dot(act.up)
	var u: Vector3 = p.normalized()
	var g: Vector3 = field.terrain.ground(u)
	return g - u * SphereWater.BELOW_LAND if field.is_water(field.grid.cell_at(u)) else g


func ground_y(q: Vector3) -> float:
	return (inv * _land(frame * q)).y


## The highest solid thing at a place. The land counts whether or not its body is there yet: a base
## that has just been loaded has none under its far corners.
func _down(x: float, z: float) -> Dictionary:
	var land: float = ground_y(Vector3(x, 0, z))
	var a: Vector3 = frame * Vector3(x, high + 12.0, z)
	var hit: Dictionary = _space.intersect_ray(PhysicsRayQueryParameters3D.create(a, frame * Vector3(x, land + 0.1, z), PhysLayers.SOLID))
	if hit.is_empty():
		return {"y": land, "n": 1.0}
	return {"y": (inv * (hit["position"] as Vector3)).y, "n": (inv.basis * (hit["normal"] as Vector3)).y}


func _read_round() -> void:
	# Roofs: along each bearing outward, the near edge of anything tall and level enough.
	var bearings: int = 48
	for k: int in bearings:
		var dir := Vector3(sin(TAU * k / bearings), 0, cos(TAU * k / bearings))
		var was: float = 99.0
		var d: float = NEAR_M
		while d <= FAR_M:
			var h: Dictionary = _down(dir.x * d, dir.z * d)
			var over: float = float(h["y"]) - ground_y(dir * d)
			if over > LOW_M and was < over - 1.2 and float(h["n"]) > 0.6:
				var a: float = d - 1.4
				var b: float = d
				for j: int in 5:
					var m: float = (a + b) * 0.5
					if float(_down(dir.x * m, dir.z * m)["y"]) > float(h["y"]) - 0.8:
						b = m
					else:
						a = m
				b += 0.22
				var e: Dictionary = _down(dir.x * b, dir.z * b)
				if float(e["y"]) > float(h["y"]) - 0.8 and float(e["n"]) > 0.6:
					anchors.append({"at": Vector3(dir.x * b, float(e["y"]), dir.z * b), "kind": "roof"})
			was = over
			d += 1.4
			await _breath()
	# Posts: tall slim things, each a mesh of its own.
	var root: Node = _content()
	if root == null:
		return
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if not is_instance_valid(n) or not (n as Node3D).is_visible_in_tree() or _soft(str(n.name)) or _soft(str(n.get_parent().name)):
			continue
		var mesh: Mesh = null
		var many: MultiMesh = null
		if n is MultiMeshInstance3D:
			many = (n as MultiMeshInstance3D).multimesh
			mesh = many.mesh if many and many.transform_format == MultiMesh.TRANSFORM_3D else null
		elif n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		if mesh == null:
			continue
		var bb: AABB = mesh.get_aabb()
		if bb.size.y < 2.8 or maxf(bb.size.x, bb.size.z) > 2.4 or bb.size.y < maxf(bb.size.x, bb.size.z) * 1.6:
			continue
		var gx: Transform3D = inv * (n as Node3D).global_transform
		var cnt: int = 1 if many == null else (many.instance_count if many.visible_instance_count < 0 else many.visible_instance_count)
		for i: int in mini(cnt, 200):
			var ix: Transform3D = gx if many == null else gx * many.get_instance_transform(i)
			var d2: float = Vector2(ix.origin.x, ix.origin.z).length()
			if d2 > NEAR_M and d2 < FAR_M and ix.basis.y.normalized().y > 0.95:
				var q: Vector3 = ix * FaunaSpace.top_point(mesh, n)
				if q.y - ground_y(q) > LOW_M:
					anchors.append({"at": q, "kind": "post"})
		await _breath()


## Level, dry, open ground for a pole, `most` metres out or as far as there is any, on each bearing.
func open_ground(most: float, least: float = 5.5, apart: float = 4.5) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var p: SitePrefab = act.purpose.sm.prefab(act.site)
	var keep: Array[Vector3] = [inv * act.foot]
	# An island base has a sea of its own, laid over the globe's land: there only decks are dry.
	var sea: bool = _content() != null and _content().find_child("SiteSea", true, false) != null
	for k: int in 24:
		var dir := Vector3(sin(TAU * k / 24.0), 0, cos(TAU * k / 24.0))
		var d: float = most
		while d >= least:
			var q: Vector3 = dir * d
			d -= 1.5
			var h: Dictionary = _down(q.x, q.z)
			var over: float = float(h["y"]) - ground_y(q)
			if over < 0.05 and _wet(q) or sea and over < 0.25 or over < -0.3 or over > 2.0 or float(h["n"]) < 0.93:
				continue
			q.y = float(h["y"])
			if Vector2(q.x - _pad.x, q.z - _pad.z).length() < PAD_CLEAR_M + 1.0 or keep.any(func(o: Vector3) -> bool: return Vector2(o.x - q.x, o.z - q.z).length() < apart):
				continue
			var level: bool = true
			for j: int in 6:
				var o: Vector3 = Vector3(sin(TAU * j / 6.0), 0, cos(TAU * j / 6.0)) * 0.8
				level = level and absf(float(_down(q.x + o.x, q.z + o.z)["y"]) - q.y) < 0.3
			if level:
				out.append(q)
				break
		await _breath()
	return out


func _wet(q: Vector3) -> bool:
	var field: SphereField = act.world.get("field") as SphereField
	return field != null and field.is_water(field.grid.cell_at((frame * q).normalized()))


## Places on roofs and posts to sit on, `apart` metres from each other and nearer than `most`.
func perches(n: int, apart: float, most: float, rng: RandomNumberGenerator) -> Array[Vector3]:
	var from: Array = anchors.duplicate()
	var out: Array[Vector3] = []
	while out.size() < n and not from.is_empty():
		var i: int = rng.randi() % from.size()
		var q: Vector3 = (from[i] as Dictionary)["at"]
		from.remove_at(i)
		if Vector2(q.x, q.z).length() > most or Vector2(q.x - _pad.x, q.z - _pad.z).length() < PAD_CLEAR_M or not clear_way(q + Vector3(0, 2.5, 0), q + Vector3(0, 0.1, 0)):
			continue
		if out.all(func(o: Vector3) -> bool: return o.distance_to(q) >= apart):
			out.append(q)
	return out


# --- Ropes ----------------------------------------------------------------------------------------

## The curve a rope of length l hangs in between two points dx apart sideways, the second `rise`
## higher: x = its scale (a), y = where its lowest point is.
static func hang(dx: float, rise: float, l: float) -> Vector2:
	dx = maxf(dx, 0.04)
	var need: float = maxf(sqrt(maxf(l * l - rise * rise, 0.0)) / dx, 1.0004)
	var u: float = sqrt(6.0 * (need - 1.0)) if need < 3.0 else log(2.0 * need) + log(log(2.0 * need))
	for k: int in 7:
		u = maxf(0.01, u - (sinh(u) - need * u) / maxf(cosh(u) - need, 0.0001))
	var a: float = dx / (2.0 * u)
	return Vector2(a, dx * 0.5 - a * asinh_(rise / (2.0 * a * sinh(u))))


static func asinh_(x: float) -> float:
	return signf(x) * log(absf(x) + sqrt(x * x + 1.0))


## The point s metres along that rope (x sideways, y up, from its first end).
static func along(c: Vector2, s: float) -> Vector2:
	var x: float = c.y + c.x * asinh_(s / c.x + sinh(-c.y / c.x))
	return Vector2(x, c.x * (cosh((x - c.y) / c.x) - cosh(c.y / c.x)))


## Whether a rope of length l from a to b, with cloth `low` metres down from it
## but for its first `bare` metres, hangs clear of everything, over heads and
## away from the pad.
func rope_free(a: Vector3, b: Vector3, l: float, low: float, bare: float = 1.2) -> bool:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var dx: float = flat.length()
	var dir: Vector3 = flat / maxf(dx, 0.001)
	var c: Vector2 = hang(dx, b.y - a.y, l)
	var n: int = maxi(8, ceili(l / 1.1))
	var was := Vector3.ZERO
	for i: int in range(0, n + 1):
		var s: float = lerpf(0.7, l - 0.35, float(i) / n)
		var p: Vector2 = along(c, s)
		var q: Vector3 = a + dir * p.x + Vector3(0, p.y, 0)
		if Vector2(q.x - _pad.x, q.z - _pad.z).length() < PAD_CLEAR_M or _swept(q) or _swept(q - Vector3(0, low * 0.6, 0)):
			return false
		var cloth: bool = s > bare and s < l - 1.6
		if q.y - ground_y(q) < (HEAD_ROOM_M if cloth else 2.6):
			return false
		if i > 0:
			if not clear_way(was, q):
				return false
			if cloth and not (clear_way(was - Vector3(0, low, 0), q - Vector3(0, low, 0)) and clear_way(q, q - Vector3(0, low, 0))):
				return false
		was = q
	return true

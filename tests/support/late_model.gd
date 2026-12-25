extends GutTest
## What the tests of the late works' models share (test_late_ochre.gd, _tidewell, _rime, _anvil): a work is built
## straight from its script, the way systems/late/late_works.gd does it (_stand, _harden, _free), without a planet,
## and measured against docs/LATE_WORKS.md. An engine error while it is built fails the test by itself.

const Ride := preload("res://systems/late/late_ride.gd")

const TRIS: int = 120000      # "Budget per work at its last stage"
const LAMPS: int = 6
const LAMPS_LOW: int = 2
const FOOT: float = -0.9      # the ground is uneven by up to 0.6 m: what carries a work goes on well below that
const PIT: float = -6.0       # and nothing needs to go deeper than this
const GLOBE_R: float = 1450.0


## The ground round a base falls away with the globe.
static func _ground(p: Vector3) -> float:
	return -(p.x * p.x + p.z * p.z) / (2.0 * GLOBE_R)


static func _stages(planet: String, id: String) -> int:
	return (LateWorks.def(id, planet).get("stages", []) as Array).size()


## The works of a planet, so that a new one cannot come without a test.
func _all_named(planet: String, ids: Array[String]) -> void:
	var have: Array[String] = []
	for d: Dictionary in LateWorks.defs(planet):
		have.append(str(d["id"]))
	assert_eq(have, ids, "each late work of %s has its test in this file" % planet)


## A work with `stage` stages, in the tree.
func _raise(planet: String, id: String, stage: int, low: bool = false) -> Node3D:
	var script := load(str(LateWorks.def(id, planet).get("model", ""))) as GDScript
	assert_not_null(script, "%s has a model" % id)
	if script == null:
		return null
	var t0: int = Time.get_ticks_usec()
	var root: Node3D = script.call("build", stage, {"low": low, "seed": hash(id), "ground": _ground})
	assert_not_null(root, "%s stage %d is built" % [id, stage])
	if root == null:
		return null
	add_child_autofree(root)
	gut.p("%s stage %d%s: built in %.0f ms" % [id, stage, " on Low" if low else "", (Time.get_ticks_usec() - t0) / 1000.0])
	return root


## The first and the last stage, and the last one again as Low builds it.
func _prove(planet: String, id: String) -> void:
	var last: int = _stages(planet, id)
	assert_gte(last, 2, "%s grows in stages" % id)
	var full: int = 0
	for n: int in [1, last]:
		var what: String = "%s stage %d" % [id, n]
		var root: Node3D = _raise(planet, id, n)
		if root == null:
			return
		var fresh: Node = root.get_node_or_null("New")
		assert_not_null(fresh, what + ": what this stage adds is under New, the purchase film raises it")
		if fresh:
			assert_gt(fresh.get_child_count(), 0, what + " adds something")
		root.call("set_night", 1.0)
		full = _judge(root, what)
		assert_lte(full, TRIS, what + ": triangles")
		_judge_lamps(root, what, 1 if n == last else 0, LAMPS)  # the Long Slide has its first lamps in stage 2
		_judge_facts(root, what)
		await _harden(root, what)
		await _gone(root, what)
	# On Low, twice: meshes made once and shared stay for good, so only the second time tells what is left behind.
	var left: Array[PackedInt64Array] = []
	for again: int in 2:
		var what: String = "%s on Low" % id
		var root: Node3D = _raise(planet, id, last, true)
		if root == null:
			return
		root.call("set_night", 1.0)
		if again == 0:
			assert_lte(_judge(root, what), full, what + ": not more triangles than on the other presets")
			_judge_lamps(root, what, 1, LAMPS_LOW)
		await _harden(root, what)
		await _gone(root, what)
		left.append(_counts())
	gut.p("%s built twice: nodes, orphans, resources %s -> %s" % [id, left[0], left[1]])
	assert_lt(left[1][0] - left[0][0], 4, id + ": no nodes left behind")
	assert_lte(left[1][1], left[0][1], id + ": no orphans left behind")
	assert_lt(left[1][2] - left[0][2], 5, id + ": no meshes or materials left behind")


static func _counts() -> PackedInt64Array:
	return PackedInt64Array([int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))])


# --- what is drawn ----------------------------------------------------------------------------

## Every corner is a number, every face has a material, and what is drawn would not fall over: it goes into the ground
## and its weight is between its feet. Returns the triangles drawn.
func _judge(root: Node3D, what: String) -> int:
	assert_eq(", ".join(_lost(root)), "", what + ": every part has a place")
	var tris: int = 0
	var surfaces: int = 0
	var broken := PackedStringArray()
	var bare := PackedStringArray()
	var heart := Vector3.ZERO
	var corners: int = 0
	var feet := PackedVector2Array()
	var deep: float = 0.0
	var high: float = 0.0
	var inv: Transform3D = root.global_transform.affine_inverse()
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n
		var mesh: Mesh = null
		var copies: int = 1
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			mesh = (g as MultiMeshInstance3D).multimesh.mesh
			copies = (g as MultiMeshInstance3D).multimesh.instance_count
		if mesh == null:
			continue
		var drawn: bool = g.layers != 0 and g.is_visible_in_tree()  # the plain shapes for the collider are in no layer
		var at: Transform3D = inv * g.global_transform
		var box: AABB = at * mesh.get_aabb()
		for i: int in mesh.get_surface_count():
			var a: Array = mesh.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			# A sum with one bad number in it is bad itself.
			var sum := Vector3.ZERO
			for p: Vector3 in v:
				sum += p
			var uv_sum := Vector2.ZERO
			if a[Mesh.ARRAY_TEX_UV] != null:
				for q: Vector2 in a[Mesh.ARRAY_TEX_UV] as PackedVector2Array:
					uv_sum += q
			if not sum.is_finite() or not uv_sum.is_finite():
				broken.append("%s:%d" % [g.name, i])
				continue
			if not drawn or v.is_empty():
				continue
			surfaces += 1
			var idx: Variant = a[Mesh.ARRAY_INDEX]
			@warning_ignore("integer_division")
			tris += ((idx as PackedInt32Array).size() if idx != null else v.size()) / 3 * copies
			if not _painted(g, mesh, i):
				bare.append("%s:%d" % [g.name, i])
			if g is MultiMeshInstance3D:
				continue  # without a window nobody keeps where the copies stand
			heart += at * (sum / v.size()) * v.size()
			corners += v.size()
			high = maxf(high, box.end.y)
			if box.position.y < FOOT and g.name != &"Halo":  # the glow round a lamp is no part of the building
				for p: Vector3 in v:
					var q: Vector3 = at * p
					if q.y < FOOT:
						feet.append(Vector2(q.x, q.z))
						deep = minf(deep, q.y)
	gut.p("%s: %d triangles in %d surfaces, from %.1f to %.1f m" % [what, tris, surfaces, deep, high])
	assert_eq(", ".join(broken), "", what + ": every corner is a finite number")
	assert_eq(", ".join(bare), "", what + ": every face has a material")
	assert_gt(tris, 500, what + ": there is something to see")
	assert_gt(feet.size(), 2, what + ": its footings go %.1f m into the ground" % -FOOT)
	assert_gt(deep, PIT, what + ": and no part hangs far below it")
	if feet.size() > 2 and corners > 0:
		heart /= corners
		var stand: PackedVector2Array = Geometry2D.convex_hull(feet)
		assert_gt(_area(stand), 100.0, what + ": the ground between its feet, square metres")
		assert_true(Geometry2D.is_point_in_polygon(Vector2(heart.x, heart.z), stand), what + ": its weight at %s is between its feet" % heart)
	var top: Vector3 = root.get_meta("top", Vector3.ZERO)
	assert_gt(high, top.y * 0.7, what + ": as high as the film's camera is told")
	return tris


static func _painted(g: GeometryInstance3D, mesh: Mesh, i: int) -> bool:
	var m: Material = (g as MeshInstance3D).get_active_material(i) if g is MeshInstance3D else g.material_override
	if m == null:
		m = mesh.surface_get_material(i)
	return m != null and (not m is ShaderMaterial or (m as ShaderMaterial).shader != null)


## The parts whose place is not a number.
static func _lost(root: Node3D) -> PackedStringArray:
	var out := PackedStringArray()
	if not root.transform.is_finite():
		out.append(str(root.name))
	for n: Node in root.find_children("*", "Node3D", true, false):
		if not (n as Node3D).transform.is_finite():
			out.append(str(n.name))
	return out


static func _area(ring: PackedVector2Array) -> float:
	var twice: float = 0.0
	for i: int in ring.size():
		twice += ring[i].cross(ring[(i + 1) % ring.size()])
	return absf(twice) * 0.5


## From `least` to `most` lamps, none with a shadow, and brighter by night than by day.
func _judge_lamps(root: Node3D, what: String, least: int, most: int) -> void:
	var lamps: Array[Node] = root.find_children("*", "Light3D", true, false)
	assert_between(lamps.size(), least, most, what + ": lamps")
	if lamps.is_empty():
		return
	for n: Node in lamps:
		assert_false((n as Light3D).shadow_enabled, what + ": a lamp without a shadow")
	root.call("set_night", 1.0)
	var night: float = _shine(lamps)
	root.call("set_night", 0.0)
	assert_gt(night, _shine(lamps), what + ": lit at night")
	root.call("set_night", 1.0)


static func _shine(lamps: Array[Node]) -> float:
	var sum: float = 0.0
	for n: Node in lamps:
		sum += (n as Light3D).light_energy if (n as Light3D).visible else 0.0
	return sum


# --- what the game asks of it -----------------------------------------------------------------

func _judge_facts(root: Node3D, what: String) -> void:
	var desk: Vector3 = root.get_meta("console", Vector3.INF)
	assert_true(desk.is_finite() and desk.z > 0.0 and absf(desk.y) < 1.0, what + ": the desk for the next stage stands on the yard's side")
	var top: Vector3 = root.get_meta("top", Vector3.INF)
	assert_true(top.is_finite() and top.y > 5.0, what + ": its highest point is known")
	var cams: Array = root.call("film_cams")
	assert_gt(cams.size(), 0, what + ": the purchase film has pictures")
	for c: Array in cams:
		var from: Vector3 = c[0]
		var to: Vector3 = c[1]
		assert_true(from.is_finite() and to.is_finite() and from.y > 0.0 and from.distance_to(to) > 1.0, what + ": a camera over the ground that looks at something")
		assert_between(float(c[2]), 1.0, 10.0, what + ": seconds of a picture")


## Solid, with its ride, as in the game; and Lumi has room at the desk.
func _harden(root: Node3D, what: String) -> void:
	var body: StaticBody3D = SitePrefab.collision_for(root, root)
	var faces: int = 0
	for n: Node in body.get_children():
		@warning_ignore("integer_division")
		faces += ((n as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces().size() / 3
	assert_gt(faces, 12, what + " is solid")
	if root.has_method("ride_path"):
		assert_not_null(Ride.attach(self, root), what + ": its ride is there")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ball := SphereShape3D.new()
	ball.radius = 0.35
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.collision_mask = PhysLayers.SOLID
	ask.transform = Transform3D(Basis(), root.to_global((root.get_meta("console", Vector3.ZERO) as Vector3) + Vector3(0, 0.9, 0)))
	var hit: bool = false
	for h: Dictionary in root.get_world_3d().direct_space_state.intersect_shape(ask, 16):
		hit = hit or h["collider"] == body
	assert_false(hit, what + ": nothing solid where Lumi stands to buy the next stage")


## Freed as the game does it when Lumi is far away: every node of it is gone.
func _gone(root: Node3D, what: String) -> void:
	await get_tree().process_frame
	assert_eq(", ".join(_lost(root)), "", what + ": every part still has a place after a few frames")
	var ids: Dictionary = {root.get_instance_id(): str(root.name)}
	for n: Node in root.find_children("*", "", true, false):
		ids[n.get_instance_id()] = str(n.name)
	root.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	var still := PackedStringArray()
	for id: int in ids:
		if is_instance_id_valid(id):
			still.append(ids[id])
	assert_eq(", ".join(still), "", what + ": all %d nodes are gone" % ids.size())


# --- rides ------------------------------------------------------------------------------------

## From the lift's foot to the end of the way down, without Lumi: the line, the lift, the camera, and the seat moved
## along the line while the model is told about it.
func _prove_ride(planet: String, id: String) -> void:
	var root: Node3D = _raise(planet, id, _stages(planet, id), true)
	if root == null:
		return
	var line: Curve3D = root.call("ride_path")
	assert_not_null(line, id + " has a way down")
	if line == null:
		return
	var long: float = line.get_baked_length()
	var pts: PackedVector3Array = line.get_baked_points()
	gut.p("%s: %.0f m from %s to %s" % [id, long, pts[0], pts[pts.size() - 1]])
	assert_between(long, 100.0, 1500.0, id + ": metres of the way down")
	var sum := Vector3.ZERO
	var under: float = INF
	for p: Vector3 in pts:
		sum += p
		under = minf(under, p.y - _ground(p))
	assert_true(sum.is_finite(), id + ": every point of it is a finite number")
	assert_gt(under, -0.2, id + ": it never goes under the ground")
	assert_gt(pts[0].y, 20.0, id + ": it starts high up")
	assert_between(pts[pts.size() - 1].y, -0.5, 2.0, id + ": it ends where he can step off")

	var stops: Array = root.call("ride_lift")
	assert_gte(stops.size(), 2, id + ": the lift has a foot and a top")
	for p: Vector3 in stops:
		assert_true(p.is_finite(), id + ": a place of the lift")
	assert_between((stops[0] as Vector3).y, -0.5, 1.5, id + ": he gets on at the ground")
	assert_lt((stops[stops.size() - 1] as Vector3).distance_to(pts[0]), 4.0, id + ": from the lift he walks to the start")
	if root.has_method("ride_lift_cam"):
		for k: float in [0.0, 0.5, 1.0]:
			var eye: Vector3 = root.call("ride_lift_cam", k)
			assert_true(eye.is_finite() and eye.y > 1.0, id + ": the camera beside the lift")
	var speed: Dictionary = root.call("ride_speed")
	assert_true(float(speed["min"]) > 0.0 and float(speed["max"]) >= float(speed["min"]) and float(speed["end"]) > 0.0, id + ": it moves, %s" % speed)
	assert_ne(str(root.call("ride_prompt")), "", id + " says what the key does")

	var seat: Node3D = root.call("ride_car") if root.has_method("ride_car") else null
	var home: Transform3D = seat.transform if seat else Transform3D.IDENTITY
	for k: int in 21:
		var s: float = long * k / 20.0
		var lean: float = root.call("ride_bank", s)
		assert_true(is_finite(lean) and absf(lean) < PI * 0.5, id + ": it leans, it does not turn over")
		if seat:
			seat.global_position = root.to_global(line.sample_baked(s))
		root.call("ride_at", s, 9.0, true)
		if k % 5 == 0:
			await get_tree().process_frame
		assert_eq(", ".join(_lost(root)), "", "%s: every part has a place %.0f m down" % [id, s])
	root.call("ride_at", long, 0.0, false)
	if seat:
		seat.transform = home
	await _gone(root, id + " after a ride")

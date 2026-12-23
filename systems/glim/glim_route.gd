extends RefCounted
## The first few steps of a walk. Follow the same land graph as the crews,
## then fit the projected arrows between actual walls, pavement and ramps.

const STEP_M := 2.2
const COUNT := 3
const TURNS := [0.0, 0.5, -0.5, 0.97, -0.97, 1.4, -1.4]
const FIRST_TURNS := TURNS + [1.95, -1.95]

## Arrows in the trail. A long one goes on round the next corner (_go_on).
var count: int = COUNT:
	set(n):
		count = n
		(_nearby.shape as SphereShape3D).radius = STEP_M * n + 2.5
var field: SphereField
var terrain: SphereTerrain
var space: PhysicsDirectSpaceState3D
var blocked: Dictionary
var _sites: OrbitSites
var _from := -1
var _to := -1
var _via := Vector3.ZERO
var _terraces: TerraceWalk
var _body_check := PhysicsShapeQueryParameters3D.new()
var _nearby := PhysicsShapeQueryParameters3D.new()
var _blocked_from := Vector3.INF
var _blocked_to := Vector3.ZERO


func _init() -> void:
	# Match Patch._fit_shape. Carried bales disable their collision shape.
	var body := CylinderShape3D.new()
	body.radius = Patch.BODY_R
	body.height = 0.95
	_body_check.shape = body
	var reach := SphereShape3D.new()
	reach.radius = STEP_M * COUNT + 2.5
	_nearby.shape = reach
	_nearby.collision_mask = PhysLayers.CUBE


## One local physics query, independent of the number of bales in the yard.
func bales_near(at: Vector3) -> bool:
	_nearby.transform = Transform3D(Basis.IDENTITY, at)
	return not space.intersect_shape(_nearby, 1).is_empty()


## Juno's lamp can see over a bale that stops Lumi. Check the first stride
## from his feet, leaving cargo beside the destination out of the way.
func bale_in_first_step(at: Vector3, dest: Vector3) -> bool:
	return terrain != null and bales_near(at) and not _bale_clear(at, at.move_toward(dest, STEP_M))


func _bale_clear(start: Vector3, end: Vector3) -> bool:
	return _body_clear(start, end, PhysLayers.CUBE)


## A ray can pass a street fixture that catches Lumi's shoulder. Sweep the
## same body for street obstacles and cargo, keeping cargo redraws separate.
func _body_clear(start: Vector3, end: Vector3, mask: int) -> bool:
	_body_check.collision_mask = mask
	var frame := SphereGrid.frame(start)
	var center := start + frame.y * 0.725
	var motion := end - start
	_body_check.transform = Transform3D(frame, center)
	_body_check.motion = motion
	if space.cast_motion(_body_check)[0] < 1.0:
		return false
	# cast_motion ignores bodies already touching the cylinder. Check just
	# inside the proposed step so walking away from a stack is still legal.
	_body_check.motion = Vector3.ZERO
	_body_check.transform.origin = center + motion.normalized() * 0.12
	return space.intersect_shape(_body_check, 1).is_empty()


func setup(world: Node) -> void:
	field = world.get("field") as SphereField
	if field:
		terrain = field.terrain
	var orbit := world.get("orbit") as SliceOrbit
	_sites = orbit.sites if orbit else null
	if orbit and orbit.crews and orbit.crews.crew:
		blocked = orbit.crews.crew.blocked


func _passable(cell: int) -> bool:
	return not field.is_water(cell) and not blocked.has(cell)


## Both the spring's planting beds and the quarry's wall cut across
## multiple hexes. Link their openings once per dressing.
## Probe both shoulders for the parked ship and new yard machinery.
class TerraceWalk:
	var owner_id: int
	var frame: Transform3D
	var placements: int
	var console: Vector3
	var rim := 0.0
	var graph := AStar2D.new()
	var ray := PhysicsRayQueryParameters3D.new()
	var points := PackedVector2Array()

	func _init(site: Node3D, space: PhysicsDirectSpaceState3D) -> void:
		owner_id = site.get_instance_id()
		frame = site.global_transform
		console = site.get_meta("landmark").pos
		ray.collision_mask = PhysLayers.SOLID
		ray.hit_from_inside = true
		var gates: PackedVector2Array = site.get_meta("terrace_gates", PackedVector2Array())
		var half_bed := 2.75
		for gate: Vector2 in gates:
			points.append(gate - gate.normalized() * half_bed)
			points.append(gate + gate.normalized() * half_bed)
		for radius: float in [7.0, 12.25, 17.75, 23.25, 29.0]:
			var sides := ceili(TAU * radius / 7.5)
			for i: int in sides:
				points.append(Vector2.from_angle(TAU * i / sides) * radius)
		rim = float(site.get_meta("quarry_rim", 0.0))
		if rim > 0.0:
			# The ends of the quarry wall are open. Link the inner
			# apron to a half-circle outside the lip via both exits.
			for side: float in [-1.0, 1.0]:
				for radius: float in [36.0, 43.0]:
					points.append(Vector2(radius * side, 0.0))
			var spans := ceili(PI * rim / 7.5)
			for i: int in spans + 1:
				points.append(Vector2.from_angle(PI + PI * i / spans) * rim)
		for i: int in points.size():
			graph.add_point(i, points[i])
			for j: int in i:
				if points[i].distance_squared_to(points[j]) < 81.0 and clear(space, points[i], points[j]):
					graph.connect_points(i, j)

	func raised(p: Vector2) -> Vector3:
		# Clear the shallow dune outside the planting beds.
		return frame * Vector3(p.x, 0.90 + maxf(0, p.length() - 22.0) * 0.07, p.y)

	func clear(space: PhysicsDirectSpaceState3D, a: Vector2, b: Vector2) -> bool:
		var side := (b - a).normalized().orthogonal() * (Patch.BODY_R + 0.22)
		# The lowest inner wall is only 70 cm tall. A second check at
		# shoulder height catches the rocket parked over the inner bed.
		var inside := minf(a.length(), b.length()) < 20.0
		var height := 0.56 if inside else 0.98
		for offset: Vector2 in [Vector2.ZERO, side, -side]:
			ray.from = frame * Vector3(a.x + offset.x, height, a.y + offset.y)
			ray.to = frame * Vector3(b.x + offset.x, height, b.y + offset.y)
			if not space.intersect_ray(ray).is_empty():
				return false
			if inside:
				ray.from += frame.basis.y * 0.55
				ray.to += frame.basis.y * 0.55
				if not space.intersect_ray(ray).is_empty():
					return false
		return true

	func attach(space: PhysicsDirectSpaceState3D, point: Vector2, id: int) -> void:
		graph.add_point(id, point)
		for i: int in points.size():
			if point.distance_squared_to(points[i]) < 121.0 and clear(space, point, points[i]):
				graph.connect_points(id, i)

	func turn(space: PhysicsDirectSpaceState3D, at: Vector3, dest: Vector3) -> Vector3:
		var local := frame.affine_inverse()
		var start := local * at
		var end := local * dest
		var a := Vector2(start.x, start.z)
		var b := Vector2(end.x, end.z)
		var edge := rim if rim > 0.0 else 32.0
		if Geometry2D.get_closest_point_to_segment(Vector2.ZERO, a, b).length() > edge:
			return Vector3.ZERO
		if a.length() > edge + 6.0:
			# Outside the quarry apron the normal land route knows about
			# the surrounding cliffs and blocked hexes. Let it get us close.
			if rim > 0.0:
				return Vector3.ZERO
			return raised(a.limit_length(edge - 2.0))
		b = b.limit_length(edge + 1.0 if b.y <= 0.0 else 33.0)
		var approaching := b.distance_to(Vector2(console.x, console.z)) < 1.5
		if approaching:
			if a.distance_to(b) <= HubPurpose.LANDMARK_REACH_M:
				return Vector3.ZERO
			# E reaches across the wall. Approach from the nearest
			# inner bed that puts the console comfortably in range.
			b = b.limit_length(11.0 if b.length() < 21.0 else 17.75)
		if clear(space, a, b):
			if approaching:
				return raised(b)
			return dest if at.distance_to(dest) > 12.0 else Vector3.ZERO
		var id := points.size()
		attach(space, a, id)
		attach(space, b, id + 1)
		var path := graph.get_point_path(id, id + 1)
		graph.remove_point(id)
		graph.remove_point(id + 1)
		# Aim for the last bend we can walk straight to. The three arrows
		# never cut a corner through a wall on the way to the next gate.
		for i: int in range(path.size() - 1, 0, -1):
			if a.distance_squared_to(path[i]) > 12.0 * 12.0 or not clear(space, a, path[i]):
				continue
			if a.distance_to(path[i]) < STEP_M and i < path.size() - 1:
				var ahead := path[i].move_toward(path[i + 1], STEP_M)
				if clear(space, a, ahead):
					return raised(ahead)
			if a.distance_to(path[i]) >= 1.1:
				return raised(path[i])
		return Vector3.ZERO


func terrace_turn(at: Vector3, dest: Vector3) -> Vector3:
	if not field or not terrain or not space or not is_instance_valid(_sites):
		return Vector3.ZERO
	if not _sites.sm or not _sites.purpose or _sites.sm.planet_id != "ochre":
		return Vector3.ZERO
	var yard := _sites.sm.prefab(_sites.purpose.site)
	if not yard or not yard.is_built or not yard.content:
		return Vector3.ZERO
	for part: Node in yard.content.get_children():
		if part is Node3D and (part.has_meta("terrace_gates") or part.has_meta("quarry_rim")):
			var placements := hash(HubPlan.peek(_sites.purpose.site).get("yard", {}))
			if not _terraces or _terraces.owner_id != part.get_instance_id() or _terraces.placements != placements:
				_terraces = TerraceWalk.new(part, space)
				_terraces.placements = placements
			return _terraces.turn(space, at, dest)
	return Vector3.ZERO


## A broad round structure can obstruct the last street within a single
## hex. Follow the nearer tangent, leaving room for Lumi beside the marks.
## The ordinary floor and wall probes still check every projected step.
func _around_site(at: Vector3, dest: Vector3) -> Vector3:
	if not is_instance_valid(_sites) or not _sites.sm or not _sites.purpose:
		return Vector3.ZERO
	var yard := _sites.sm.prefab(_sites.purpose.site)
	if not yard or not yard.is_built or not yard.content:
		return Vector3.ZERO
	for part: Node in yard.content.get_children():
		if not (part is Node3D and part.has_meta("guide_disc")):
			continue
		var disc: Dictionary = part.get_meta("guide_disc")
		var up := at.normalized()
		var center := ((part as Node3D).to_global(disc.center) - at).slide(up)
		var goal := (dest - at).slide(up)
		var ahead := goal.normalized()
		if center.dot(ahead) <= 0.0 or center.dot(ahead) >= goal.length():
			continue
		var side := center.dot(up.cross(ahead))
		var radius := float(disc.radius) + STEP_M * 0.5  # a body width past the boards
		if absf(side) >= radius:
			# Hold the clear lane past the rim even if an adjacent hex would
			# send the next gesture back toward the machine.
			if absf(side) < radius + count * STEP_M:
				return dest
			continue
		var angle := asin(minf(radius / center.length(), 1.0))
		if center.length() < radius:
			angle += 0.25  # step out if Lumi already walked up to the rim
		var tangent := center.normalized().rotated(up, -angle if side > 0.0 else angle)
		return at + tangent * (count + 1) * STEP_M
	return Vector3.ZERO


## For nearby goals, stay on the actual street. For distant ones use a
## bounded search once per hex. A bridge repair/crossing objective already
## directs Lumi to the ramp and then across the deck, including water cells.
func _turn(at: Vector3, dest: Vector3) -> Vector3:
	var bend := _around_site(at, dest)
	if bend != Vector3.ZERO:
		return bend
	if at.distance_to(dest) < 25.0 or Bellford.deck_at(at) or Bellford.deck_at(dest) or Bellford.deck_at((at + dest) * 0.5):
		return dest
	var a := field.hex_at(at)
	var b := field.hex_at(dest)
	if a < 0 or b < 0:
		return dest
	if a != _from or b != _to:
		_from = a
		_to = b
		_via = Vector3.ZERO
		var path := SpherePath.astar_grid(field.grid, a, b, _passable, 240)
		if path.size() > 2:
			_via = terrain.ground(field.grid.centers[path[1]])
	return _via if _via != Vector3.ZERO else dest


## The first walk can start behind the yard or across the Wend. The pad
## is too far for the local land search. Join the marked stretch of road,
## then sight along it far enough to coast between gestures at full boost.
func road_turn(at: Vector3, dest: Vector3) -> Vector3:
	if not terrain or terrain.service_clear_m <= 0.0 or at.distance_to(dest) < 150.0:
		return Vector3.ZERO
	var normal := terrain.service_normal
	var here := at.slide(normal).normalized()
	if normal.cross(here).dot(dest - at) <= 0.0:
		return Vector3.ZERO
	var entry := terrain.service_mid.rotated(normal, -acos(terrain.service_limit))
	var along := entry.signed_angle_to(here, normal) * terrain.R
	# A restored pre-repair profile can already have the Garden Row walk.
	# Route to the control panel, never onto the missing deck.
	if along < 0.0 and Bellford.active() and not Bellford.bridge_fixed() and Bellford.inst.inland() \
			and Bellford.inst.so.globe.terrain == terrain:
		var panel := Bellford.repair_spot()
		if panel != Vector3.ZERO:
			return Bellford.inst._bank_target(at, panel, true)
	if along < 0.0 and Bellford.active() and Bellford.bridge_fixed():
		# Both banks can finish while Lumi is still on the east side.
		# Reuse the dry approach, rails and runout from the crossing task.
		var turn := Bellford.inst.crossing_target({"bank": "west"}, at)
		if turn.has("pos"):
			return turn.pos
	var on_road := terrain.on_service_road(at)
	var lead := 105.0 if on_road else 32.0
	var aim := terrain.ground(entry.rotated(normal, maxf(0.0, along + lead) / terrain.R))
	if on_road:
		return aim
	# A crew route excludes entire blocks beside buildings. Lumi can
	# take the pavement. Avoid wet bends, then probe the actual walls.
	return Bellford.inst._bank_target(at, aim, not Bellford.bridge_fixed()) if Bellford.active() else _turn(at, aim)


func guide(at: Vector3, dest: Vector3, offset := Vector3.ZERO, bend := Vector3.ZERO) -> Array[Transform3D]:
	_blocked_from = Vector3.INF
	if not terrain or not space:
		return []
	var bales := bales_near(at)
	var probe: Callable = _step_around_bales if bales else _step
	if bend != Vector3.ZERO:
		return steps(at, bend, probe, true, bales, count)
	# With loose cargo in reach, check the first step from Lumi's feet.
	# Else the side trail keeps the marks visible past his shoulder.
	if not bales and offset != Vector3.ZERO:
		var side := steps(at + offset, _turn(at + offset, dest), probe, false, false, count)
		if not side.is_empty():
			return _go_on(side, dest, probe)
	return _go_on(steps(at, _turn(at, dest), probe, false, bales, count), dest, probe)


## The street search answers one corner at a time. A long trail asks again from its last arrow, and
## stops where the way would double back.
func _go_on(marks: Array[Transform3D], dest: Vector3, probe: Callable) -> Array[Transform3D]:
	if count <= COUNT:
		return marks
	for corner: int in 3:
		if marks.is_empty() or marks.size() >= count:
			break
		var end: Transform3D = marks.back()
		var more := steps(end.origin, _turn(end.origin, dest), probe, false, false, count - marks.size())
		if more.is_empty() or (more[0].origin - end.origin).dot(-end.basis.z) < -0.1:
			break
		marks.append_array(more)
	return marks


func _step_around_bales(start: Vector3, stride: Vector3) -> Variant:
	var end: Variant = _step(start, stride)
	if end == null:
		return null
	if not _bale_clear(start, end):
		if _blocked_from == Vector3.INF:
			_blocked_from = start
			_blocked_to = end
		return null
	return end


## Recheck only the first step that forced a detour. Another stack in
## the same block can stay put after the driver clears our path.
func bale_lane_reopened() -> bool:
	return _blocked_from != Vector3.INF and _bale_clear(_blocked_from, _blocked_to)


## Each arrow lies in the local tangent plane. Stop at a dead end instead
## of leading a player through a wall or across an unrepaired span.
static func steps(at: Vector3, goal: Vector3, probe: Callable, gate: bool = false, beside_bales := false, most: int = COUNT) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var last := Vector3.ZERO
	for i: int in most:
		var up := at.normalized()
		var ahead := (goal - at).slide(up)
		if ahead.length() < (1.05 if gate else STEP_M):
			break
		var stride := STEP_M
		if gate and ahead.length() < (most - i) * STEP_M * 1.3:
			# Draw the final arrow on the bend, even on a short approach.
			stride = ahead.length() / clampi(roundi(ahead.length() / STEP_M), 1, most - i)
		var start := at
		# A post or bale against the scoop can require one step back and sideways.
		for angle: float in (FIRST_TURNS if (gate or beside_bales) and i == 0 else TURNS):
			var heading := ahead.normalized().rotated(up, angle)
			if last.dot(heading) < -0.1:
				continue
			var point: Variant = probe.call(at, heading * stride)
			if point == null:
				continue
			at = point
			last = (at - start).normalized()
			var right := last.cross(up).normalized()
			var normal := right.cross(last).normalized()
			out.append(Transform3D(Basis(right, normal, -last), at + normal * 0.075))
			break
		if start == at:
			break
	return out


## Project to the real walking surface. A repaired bridge lives above the
## water, and kerbs and the yard's paving sit above the terrain mesh.
func _floor(p: Vector3) -> Variant:
	if Bellford.deck_at(p):
		var bridge := Bellford.inst.bridge
		var local := bridge.to_local(p)
		local.y = bridge.deck_h(local.x)
		return bridge.to_global(local)
	if field.is_water(field.hex_at_exact(p)):
		return null
	var up := p.normalized()
	var ground := terrain.ground(up)
	var q := PhysicsRayQueryParameters3D.create(ground + up * 0.78, ground - up * 0.18, PhysLayers.WORLD)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return ground
	if (hit.normal as Vector3).dot(up) < 0.76:
		return null
	return hit.position


func _step(start: Vector3, stride: Vector3) -> Variant:
	var mid: Variant = _floor(start + stride * 0.5)
	if mid == null:
		return null
	var end: Variant = _floor(start + stride)
	if end == null:
		return null
	var up := start.normalized()
	if absf(up.dot(end - start)) > STEP_M * TargetReach.MAX_RISE:
		return null
	if not _body_clear(start, end, PhysLayers.SOLID):
		return null
	return end

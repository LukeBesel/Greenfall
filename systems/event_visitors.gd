class_name EventVisitor
extends Node3D
## A small passer-by of a world event (systems/events.gd): it goes along one short clear line on
## Lumi's street and minds its own business. Nothing is lost when it is ignored.
##   Trolley   a shopping trolley rolls by on its own, bumps to a halt; E sends it on its way
##   Ducks     a mallard and her ducklings in a line; robots wait, Lumi may join the end
##   Balloon   a red balloon drifts past at Lumi's height; a touch lets it go up
## WorldEvents steps it while the event runs. After that it finishes by itself (leave()) and is taken
## away once nobody looks. All numbers: data/events.json, each event's "walk".

const LEAVE_S: float = 40.0  # after this long it goes even while Lumi watches
const LEAVE_M: float = 45.0

var events: WorldEvents
var walk: Dictionary = {}
## The line it follows: unit directions of both ends, its length and how far along it is (m).
var from := Vector3.UP
var to := Vector3.UP
var run_m: float = 1.0
var along: float = 0.0
var phase: int = 0  # each kind's own step; saved with the event
var handled: bool = false  # Lumi took part
var done: bool = false  # the event is over
var _free: bool = false
var _left_t: float = 0.0
var _t: float = 0.0
var _radius: float = 1.0


static func make(id: String) -> EventVisitor:
	match id:
		"runaway_trolley":
			return Trolley.new()
		"duck_parade":
			return Ducks.new()
		"lost_balloon":
			return Balloon.new()
	return null


func setup(p_events: WorldEvents, p_walk: Dictionary, a: Vector3, b: Vector3, p_along: float, p_phase: int) -> void:
	events = p_events
	walk = p_walk
	_radius = a.length()
	from = a.normalized()
	to = b.normalized()
	run_m = maxf(from.angle_to(to) * _radius, 0.1)
	along = p_along
	phase = p_phase
	set_process(false)
	build()


func num(key: String, fallback: float) -> float:
	return float(walk.get(key, fallback))


func build() -> void:
	pass


func step(_delta: float) -> void:
	pass


## Where Lumi's mark, distance and direction point.
func spot() -> Vector3:
	return global_position


func can_use() -> bool:
	return false


func use() -> void:
	pass


# --- Ground --------------------------------------------------------------------------------------

## The street under a point of the line, `side` metres to its right.
func at(s: float, side: float = 0.0) -> Vector3:
	var u: Vector3 = from.slerp(to, clampf(s / run_m, 0.0, 1.0)).normalized()
	if side != 0.0:
		u = (u * _radius + ahead(u).cross(u) * side).normalized()
	var g: Vector3 = events._gp(u * _radius)
	if not is_inside_tree():
		return g
	var q := PhysicsRayQueryParameters3D.create(g + u * 1.2, g - u * 0.6, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else g


func ahead(u: Vector3) -> Vector3:
	return SphereMath.tangent_dir(to - from, u)


func lumi() -> Vector3:
	return events.world.patch.global_position


# --- Going away ----------------------------------------------------------------------------------

## The event is over: carry on alone and go once out of sight.
func leave() -> void:
	_free = true
	set_process(true)


func _process(delta: float) -> void:
	if not _free or events._paused():
		return
	step(delta)
	_left_t += delta
	if _gone():
		queue_free()
	elif _left_t > LEAVE_S:
		shrink(maxf(1.0 - (_left_t - LEAVE_S) / 0.6, 0.01))
		if _left_t > LEAVE_S + 0.6:
			queue_free()


func shrink(k: float) -> void:
	scale = Vector3.ONE * k


func _gone() -> bool:
	return spot().distance_to(lumi()) > LEAVE_M or not seen(spot())


func seen(p: Vector3) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam != null and (cam.is_position_in_frustum(p) or cam.is_position_in_frustum(p + p.normalized()))


# --- Runaway trolley -----------------------------------------------------------------------------

class Trolley extends EventVisitor:
	enum { ROLL, HALT, PUSHED, REST }
	const ROOM_M: float = 1.15  # it stops this short of Lumi

	var _body: MeshInstance3D
	var _solid: StaticBody3D
	var _speed: float = 0.0
	var _dir: float = 1.0
	var _end: float = 0.0
	var _rock: float = 0.0
	var _rock_v: float = 0.0
	var _clink_t: float = 0.0

	func build() -> void:
		name = "RunawayTrolley"
		_body = EventProps.trolley()
		add_child(_body)
		_solid = StaticBody3D.new()
		_solid.collision_layer = PhysLayers.PROP
		_solid.collision_mask = 0
		add_child(_solid)
		var box: AABB = _body.mesh.get_aabb()
		var shape := CollisionShape3D.new()
		var form := BoxShape3D.new()
		form.size = box.size * 0.85
		shape.shape = form
		shape.position = Vector3(0.0, box.size.y * 0.5, 0.0)
		shape.disabled = true
		_solid.add_child(shape)
		_end = run_m * num("halt_at", 0.55)
		if phase != ROLL:
			phase = HALT  # a save made in the middle of the push: it waits for another
		_place()

	func can_use() -> bool:
		return phase == HALT

	func use() -> void:
		if phase != HALT:
			return
		phase = PUSHED
		handled = true
		# Away from Lumi, whichever side he stands on.
		_dir = 1.0 if (lumi() - global_position).dot(ahead(global_position.normalized())) < 0.0 else -1.0
		_end = run_m if _dir > 0.0 else 0.0
		if absf(_end - along) < 1.0:
			_dir = -_dir
			_end = run_m - _end
		_rock_v = 1.6 * _dir
		Audio.play("clunk", 1.35, -9.0)
		done = true

	func step(delta: float) -> void:
		_t += delta
		if phase == ROLL or phase == PUSHED:
			var left: float = maxf((_end - along) * _dir, 0.0)
			# It coasts: slower as the push runs out. The first time something in the road stops it.
			var top: float = num("speed", 1.5) if phase == ROLL else num("push_speed", 2.8)
			var slow: float = 0.35 if phase == ROLL else 0.0
			_speed = move_toward(_speed, clampf(sqrt(left * 0.9), slow, top), delta * 3.0)
			var gap: Vector3 = lumi() - global_position
			var near: bool = gap.length() < ROOM_M + 0.3 and gap.dot(ahead(global_position.normalized())) * _dir > 0.0
			if left < 0.06 or near:
				_rock_v = 1.2 * _dir
				_speed = 0.0
				phase = HALT if phase == ROLL else REST
				Audio.play_at("clunk", global_position, 1.5, -13.0)
			along = clampf(along + _speed * _dir * delta, 0.0, run_m)
			_clink_t -= delta * _speed
			if _clink_t <= 0.0:
				_clink_t = 0.8
				Audio.play_at("clink", global_position, events.rng.randf_range(0.65, 0.8), -24.0, 0.04, "", 6.0, 30.0)
			_place()
		_rock_v += (-_rock * 70.0 - _rock_v * 5.0) * delta
		_rock = clampf(_rock + _rock_v * delta, -0.12, 0.12)
		_body.rotation.x = 0.0 if Settings.reduced_motion else -_rock
		var stands: bool = phase == HALT or phase == REST
		var shape: CollisionShape3D = _solid.get_child(0)
		if shape.disabled and stands and lumi().distance_to(global_position) > ROOM_M:
			shape.disabled = false
		elif not shape.disabled and not stands:
			shape.disabled = true

	func _place() -> void:
		var p: Vector3 = at(along)
		var u: Vector3 = p.normalized()
		var wander: float = 0.0 if Settings.reduced_motion else sin(along * 1.7) * 0.07
		global_transform = Transform3D(SphereMath.basis_from_up_fwd(u, ahead(u).rotated(u, wander)), p)


# --- Duck parade ---------------------------------------------------------------------------------

class Ducks extends EventVisitor:
	enum { WALK, SIT }
	const GAP_M: float = 0.42
	const FIRST_GAP_M: float = 0.62

	var _pos: Array[Vector3] = []  # mother first
	var _s := PackedFloat32Array()
	var _gait := PackedFloat32Array()
	var _step := PackedFloat32Array()
	var _sides: Dictionary = {}  # decimetre of the line -> how far aside the mother walked there
	var _side: float = 0.0
	var _wait_t: float = 0.0
	var _dawdle_t: float = -1.0
	var _joined_t: float = 0.0
	var _look_t: float = 0.0
	var _quack_t: float = 1.0
	var _crew_t: float = 0.0
	var _scale: float = 1.0
	var _big: MultiMesh
	var _small: MultiMesh

	func build() -> void:
		name = "DuckParade"
		top_level = true
		var n: int = int(num("ducklings", 5))
		_big = EventProps.duck_row(self, false, 1)
		_small = EventProps.duck_row(self, true, n)
		var tail: float = FIRST_GAP_M + GAP_M * (n - 1)
		along = maxf(along, tail)
		for i: int in n + 1:
			_s.append(along - _behind(i))
			_gait.append(0.0)
			_step.append(i * 1.3)
			_pos.append(at(_s[i]))
		_draw()

	func _behind(i: int) -> float:
		return 0.0 if i == 0 else FIRST_GAP_M + GAP_M * (i - 1)

	func spot() -> Vector3:
		return _pos[0]

	func shrink(k: float) -> void:
		_scale = k

	func step(delta: float) -> void:
		_t += delta
		if phase == WALK:
			_lead(delta)
			_make_way(delta)
			_follow(delta)
		var n: int = _pos.size()
		for i: int in range(1, n):
			var goal: float = along - _behind(i)
			var top: float = num("speed", 0.55) * 2.6
			if i == n - 1:
				goal = _last_goal(goal, delta)
			var s1: float = move_toward(_s[i], maxf(goal, _s[i]), minf(top, 0.1 + (goal - _s[i]) * 5.0) * delta if goal > _s[i] else 0.0)
			_tread(i, (s1 - _s[i]) / maxf(delta, 0.001), delta)
			_s[i] = s1
		for i: int in n:
			_pos[i] = at(_s[i], float(_sides.get(int(_s[i] * 10.0), 0.0)))
		_look_t = maxf(_look_t - delta, 0.0)
		_draw()

	## The mother: she walks on, stops for whoever is in her way, and in the end goes round them.
	func _lead(delta: float) -> void:
		var here: Vector3 = _pos[0]
		var fwd: Vector3 = ahead(here.normalized())
		var blocked: float = 0.0
		for p: Vector3 in _others():
			var d: Vector3 = p - here
			if d.length() < 1.5 and d.dot(fwd) > 0.1:
				blocked = 1.0 if d.dot(fwd.cross(here.normalized())) > 0.0 else -1.0
		if blocked != 0.0:
			if _wait_t == 0.0:
				_say(1.0)
			_wait_t += delta
		else:
			_wait_t = maxf(_wait_t - delta * 0.5, 0.0)
		var go: bool = blocked == 0.0 or _wait_t > 2.5
		_side = move_toward(_side, -blocked * 1.3 if go and blocked != 0.0 else (0.0 if _wait_t <= 0.0 else _side), delta * 0.5)
		var pace: float = num("speed", 0.55) if go else 0.0
		along = minf(along + pace * delta, run_m)
		_s[0] = along
		_sides[int(along * 10.0)] = _side
		_tread(0, pace, delta)
		_quack_t -= delta
		if _quack_t <= 0.0:
			_quack_t = events.rng.randf_range(5.0, 9.0)
			_say(1.0)
		if along >= run_m:
			phase = SIT
			done = true

	func _others() -> Array[Vector3]:
		var out: Array[Vector3] = [lumi()]
		for u: Dictionary in events.near_robots():
			out.append((u["bot"] as SphereBot).global_position)
		return out

	## Robots on their way stop for the line; one already in the middle of it drives on out.
	func _make_way(delta: float) -> void:
		_crew_t -= delta
		if _crew_t > 0.0:
			return
		_crew_t = 0.3
		for u: Dictionary in events.near_robots():
			var p: Vector3 = (u["bot"] as SphereBot).global_position
			var d: float = INF
			for q: Vector3 in _pos:
				d = minf(d, p.distance_to(q))
			if d < num("robots_wait_m", 4.5) and d > 1.7:
				events.crew().hold(u, 0.8)

	## The last duckling stops to look at something, then has to run.
	func _last_goal(goal: float, delta: float) -> float:
		if _dawdle_t < 0.0 and _s[_s.size() - 1] > run_m * 0.4:
			_dawdle_t = 1.8
			return _s[_s.size() - 1]
		if _dawdle_t > 0.0:
			_dawdle_t = maxf(_dawdle_t - delta, 0.0)
			if _dawdle_t == 0.0:
				_say(1.9)
			return _s[_s.size() - 1]
		return goal

	## Lumi walks at the end of the line for a few seconds: he is one of them now.
	func _follow(delta: float) -> void:
		if handled:
			return
		var last: Vector3 = _pos[_pos.size() - 1]
		var d: Vector3 = lumi() - last
		if d.length() < num("join_m", 2.6) and d.dot(ahead(last.normalized())) < 0.3:
			_joined_t += delta
		if _joined_t > num("join_s", 3.5):
			handled = true
			done = true
			_look_t = 2.2
			_say(1.9)

	func _tread(i: int, speed: float, delta: float) -> void:
		_gait[i] = move_toward(_gait[i], clampf(speed * 1.6, 0.0, 1.0), delta * 5.0)
		_step[i] += delta * speed * (15.0 if i == 0 else 24.0)

	func _say(pitch: float) -> void:
		Audio.play_at("quack", _pos[0], pitch, -11.0 if pitch < 1.5 else -15.0, 0.06, "", 7.0, 40.0)

	func _draw() -> void:
		for i: int in _pos.size():
			var u: Vector3 = _pos[i].normalized()
			var f: Vector3 = ahead(u)
			# Heading along its own small curve when the line goes round somebody.
			if i > 0 and _pos[i - 1].distance_to(_pos[i]) > 0.15:
				f = SphereMath.tangent_dir(_pos[i - 1] - _pos[i], u, f)
			var waddle: float = sin(_step[i]) * _gait[i] * (0.06 if Settings.reduced_motion else 0.16)
			var size: float = num("mother_size", 1.35) if i == 0 else num("duckling_size", 0.62)
			var b: Basis = SphereMath.basis_from_up_fwd(u, f) * Basis(Vector3.BACK, waddle) * Basis(Vector3.UP, waddle * 0.6)
			var lift: Vector3 = u * absf(waddle) * 0.08 * size
			var turn: float = 0.0
			if i == _pos.size() - 1 and (_look_t > 0.0 or (_dawdle_t > 0.0 and phase == WALK)):
				turn = 1.5 if _look_t > 0.0 else sin(_t * 2.0) * 1.2
			var pose: Color = Fauna.pack_custom(_step[i], _gait[i] * 0.55, turn, sin(_step[i] * 2.0) * 0.12 * _gait[i], 0, 0.25)
			var row: MultiMesh = _big if i == 0 else _small
			row.set_instance_transform(maxi(i - 1, 0), Transform3D(b.scaled_local(Vector3.ONE * size * _scale), _pos[i] + lift))
			row.set_instance_custom_data(maxi(i - 1, 0), pose)


# --- Lost balloon --------------------------------------------------------------------------------

class Balloon extends EventVisitor:
	enum { DRIFT, UP }

	var _push := Vector3.ZERO
	var _rise: float = 0.0
	var _height: float = 0.0

	func build() -> void:
		name = "LostBalloon"
		add_child(EventProps.balloon())
		phase = DRIFT
		_place()

	func step(delta: float) -> void:
		_t += delta
		if phase == DRIFT:
			along = minf(along + num("speed", 0.5) * delta, run_m)
			_place()
			var u: Vector3 = global_position.normalized()
			var gap: Vector3 = (global_position - lumi()).slide(u)
			if gap.length() < num("touch_m", 0.95):
				handled = true
				_push = SphereMath.tangent_dir(gap, u) * 1.4
				Audio.play("squeak", 1.7, -13.0)
				_let_go()
			elif along >= run_m:
				_let_go()
			return
		# Up it goes: a small bounce aside first, then higher and higher, swaying.
		var up: Vector3 = global_position.normalized()
		_rise = move_toward(_rise, num("rise_speed", 1.7), delta * 0.7)
		_height += _rise * delta
		_push = _push.lerp(ahead(up) * 0.45, SphereMath.damp(1.2, delta))
		var sway: float = 0.0 if Settings.reduced_motion else sin(_t * 1.6) * 0.3
		global_position += (up * _rise + _push + ahead(up).cross(up) * sway) * delta
		_tilt(up, 0.16)

	func leave() -> void:
		super.leave()
		if phase == DRIFT:
			_let_go()

	func _let_go() -> void:
		phase = UP
		done = true

	## It is in the sky for a while and has nothing to hide behind: gone when it is a dot.
	func _gone() -> bool:
		return _height > 38.0 or (_height > 6.0 and not seen(global_position))

	func _process(delta: float) -> void:
		_left_t = minf(_left_t, LEAVE_S - 1.0)
		super._process(delta)

	func _place() -> void:
		var p: Vector3 = at(along, sin(along * 0.55) * 0.35)
		var u: Vector3 = p.normalized()
		global_position = p + u * (num("height", 1.35) + sin(_t * 1.3) * 0.09)
		_tilt(u, 0.08)

	func _tilt(u: Vector3, amount: float) -> void:
		var a: float = 0.0 if Settings.reduced_motion else sin(_t * 1.1) * amount
		global_basis = SphereMath.basis_from_up_fwd(u, ahead(u)) * Basis(Vector3.RIGHT, a) * Basis(Vector3.BACK, a * 0.7)

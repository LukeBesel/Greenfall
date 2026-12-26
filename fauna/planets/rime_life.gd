extends RefCounted
## Rime's own habits: penguins (waddle, slide on their bellies, preen, call, huddle at night with
## the chicks in the middle), and the warm places where some animals spend the night: beside a steaming
## spring or vent ("warm_spot" nodes, planet/planets/rime/rime_site.gd), else a quiet place in a base's yard.
## A species goes to them when its data has "warm": how many metres it walks for one.
## Hooks: Fauna._update and _model_for (penguins), Fauna._take_off (snow), FaunaLife._choose (bed).

const St := Fauna.St
const NIGHT: Dictionary = {"sleep": "night"}
const WALK_S: float = 0.36
const STRIDE_M: float = 0.30  # two steps
const ROLL: float = 0.115  # radians to each side
const SLIDE_S: float = 2.3
const DOWN_S: float = 0.45  # flopping down, and getting up again
const BELLY: float = 0.142  # belly to the body's middle line, at size 1
const CHICK_BELLY: float = 0.12
const SCARE_M: float = 1.5
const HUDDLE_M: float = 0.36  # between two in the huddle


## A bed for the night near something warm, or Vector3.INF.
static func bed(fa: Fauna, a: Fauna.Animal) -> Vector3:
	var reach: float = float(FaunaRules.def(a.sp).get("warm", 0.0))
	if reach <= 0.0:
		return Vector3.INF
	var places: Array = warm_places(fa, a.home, reach)
	for k: int in 10 if not places.is_empty() else 0:
		var w: Vector4 = places[mini(k / 3, places.size() - 1)]
		var ang: float = fa._rng.randf() * TAU
		var p := Vector3(w.x, 0, w.z) + Vector3(cos(ang), 0, sin(ang)) * (w.w + fa._rng.randf_range(0.6, 3.0))
		p.y = fa._ground_y(p)
		if FaunaLife._path_ok(fa, a, p) and not FaunaLife.crowded(fa, a, p):
			return p
	return Vector3.INF


## The snow round a base of Rime is a mesh of its own over the globe's ground, up to some metres high.
## Its height (RimeHubSite.ground_y) is kept in half-metre steps, worked out the first time it is asked for.
class Snow:
	const STEP: float = 0.5
	var site: Node3D = null
	var to_site: Transform3D
	var r: float = 0.0
	var n: int = 0
	var h: PackedFloat32Array
	var next_look: int = 0

	func look(fa: Fauna) -> void:
		next_look = Time.get_ticks_msec() + 1500
		for s: Node in fa.get_tree().get_nodes_in_group("snow_ground"):
			var s3 := s as Node3D
			if s3 != null and s3.is_inside_tree() and s3.global_position.distance_to(fa.global_position) < 20.0:
				site = s3
				to_site = s3.global_transform.affine_inverse() * fa.global_transform
				r = float(s3.get("radius")) - 0.6
				n = int(ceilf(r / STEP)) * 2 + 3
				h.resize(n * n)
				h.fill(INF)

	func corner(i: int, j: int) -> float:
		var v: float = h[j * n + i]
		if v == INF:
			v = float(site.call("ground_y", (i - n / 2) * STEP, (j - n / 2) * STEP))
			h[j * n + i] = v
		return v

	func height(q: Vector3) -> float:
		var fx: float = q.x / STEP + n / 2
		var fz: float = q.z / STEP + n / 2
		var i: int = int(fx)
		var j: int = int(fz)
		return lerpf(lerpf(corner(i, j), corner(i + 1, j), fx - i), lerpf(corner(i, j + 1), corner(i + 1, j + 1), fx - i), fz - j)


## The height an animal stands at: the ground's, or the base's snow where that lies over it.
static func on_snow(fa: Fauna, p: Vector3, ground: float) -> float:
	var s := fa._snow as Snow
	if s == null:
		s = Snow.new()
		fa._snow = s
	if not is_instance_valid(s.site):
		if Time.get_ticks_msec() >= s.next_look and fa.is_inside_tree():
			s.look(fa)
		if not is_instance_valid(s.site):
			return ground
	var q: Vector3 = s.to_site * Vector3(p.x, 0.0, p.z)
	if Vector2(q.x, q.z).length() >= s.r:
		return ground
	return maxf(ground, s.height(q))


## The blocks of ice pushed up round a base have no colliders, and on a drift the prop scan misses them.
static func add_ice(fa: Fauna, space: FaunaSpace) -> void:
	on_snow(fa, Vector3.ZERO, 0.0)
	var s := fa._snow as Snow
	if s == null or not is_instance_valid(s.site):
		return
	var back: Transform3D = s.to_site.affine_inverse()
	for c: Vector3 in s.site.get("ice_spots"):
		var p: Vector3 = back * Vector3(c.x, 0.0, c.y)
		space.add_disc(Vector2(p.x, p.z), c.z)


## Warm places within reach of p, nearest first: Vector4(x, y, z, metres to stay clear of its middle).
static func warm_places(fa: Fauna, p: Vector3, reach: float) -> Array:
	var out: Array = []
	for n: Node in fa.get_tree().get_nodes_in_group("warm_spot"):
		var n3 := n as Node3D
		if n3 == null or not n3.is_visible_in_tree():
			continue
		var at: Vector3 = fa._l(n3.global_position)
		if Vector2(at.x - p.x, at.z - p.z).length() < reach and at.y - fa._ground_y(at) < 3.5:  # not a chimney's steam
			out.append(Vector4(at.x, at.y, at.z, float(n3.get_meta("warm_r", 1.0))))
	for w: Vector3 in fa._warm:
		if w.distance_to(p) < reach * 0.7:
			out.append(Vector4(w.x, w.y, w.z, 0.0))
	out.sort_custom(func(x: Vector4, y: Vector4) -> bool:
		return Vector2(x.x - p.x, x.z - p.z).length_squared() < Vector2(y.x - p.x, y.z - p.z).length_squared())
	return out


## A little snow thrown up (a ptarmigan bursting out of it).
static func snow(fa: Fauna, p: Vector3) -> void:
	Vfx.burst("soil", fa._w(p + Vector3(0, 0.08, 0)), Color(0.93, 0.96, 1.0, 0.8), 0.3)


# --- Penguins -----------------------------------------------------------------------------------

static func number(a: Fauna.Animal) -> int:
	return int(a.key.get_slice("|", 2))


static func is_chick(a: Fauna.Animal) -> bool:
	return number(a) % 3 == 2


static func model(a: Fauna.Animal) -> String:
	return a.sp + ("_chick" if is_chick(a) else "")


static func penguin(fa: Fauna, a: Fauna.Animal, dt: float) -> void:
	# base: 0 on its feet; > 0 seconds into a slide; < 0 seconds until one. pitch: how far it has tipped onto its belly.
	if a.base < 0.0:  # about to follow another one's slide
		a.base = minf(a.base + dt, 0.0)
		if a.base == 0.0:
			a.base = 0.001
		a.state = St.IDLE
		_stand(fa, a, 0.0 if a.t <= 0.0 else dt)
		return
	if a.base > 0.0:
		_slide(fa, a, dt)
		return
	if a.pitch > 0.0:
		_get_up(a, dt)
		return
	if a.state == St.SLEEP:
		_huddled(fa, a, dt)
		return
	if a.state != St.FLEE and fa._scared(a, SCARE_M):  # in the way, or Lumi rushes up: off on its belly
		var to: Vector3 = fa._flee_target(a, 6.0)
		if to.distance_to(a.pos) > 3.0 and not is_chick(a):
			_start_slide(a, to)
		else:
			a.target = to
			a.state = St.WALK
	if FaunaLife.bedtime(NIGHT, fa._night, false):
		var place: Vector3 = _huddle_place(fa, a)
		if place != Vector3.INF:
			a.target = place
			if a.pos.distance_to(place) > 0.12:
				a.state = St.WALK
			elif absf(a.roll) < 0.02:
				a.state = St.SLEEP
				return
	elif fa.has_meta("rime_beds"):
		fa.remove_meta("rime_beds")
	match a.state:
		St.WALK, St.FLEE:
			_waddle(fa, a, dt)
		_:
			_stand(fa, a, dt)


static func _waddle(fa: Fauna, a: Fauna.Animal, dt: float) -> void:
	var small: float = 0.62 if is_chick(a) else 1.0
	var speed: float = WALK_S * (1.5 if a.pos.distance_to(a.target) > 4.0 else 1.0)
	var there: bool = fa._step(a, speed, dt, 0.1)
	if there:
		a.gait = move_toward(a.gait, 0.0, dt * 1.6)
		a.roll = move_toward(a.roll, 0.0, dt * 0.6)
		if a.gait < 0.02 and absf(a.roll) < 0.02:
			a.state = St.IDLE
			a.t = fa._rng.randf_range(2.0, 6.0)
		return
	a.phase += dt * speed / (STRIDE_M * small * a.size) * TAU
	a.gait = lerpf(a.gait, 0.34, minf(dt * 4.0, 1.0))
	a.roll = lerpf(a.roll, sin(a.phase) * ROLL, minf(dt * 12.0, 1.0))
	a.bob = absf(sin(a.phase)) * 0.006
	a.tail = lerpf(a.tail, 0.9, minf(dt * 3.0, 1.0))  # flippers held out a little
	a.head_yaw = lerpf(a.head_yaw, -sin(a.phase) * 0.10, minf(dt * 5.0, 1.0))
	a.head_pitch = lerpf(a.head_pitch, 0.06, minf(dt * 3.0, 1.0))


## On its feet: looks about, preens a shoulder, bows and calls, spreads its flippers.
static func _stand(fa: Fauna, a: Fauna.Animal, dt: float) -> void:
	a.gait = move_toward(a.gait, 0.0, dt * 1.6)
	a.roll = move_toward(a.roll, 0.0, dt * 0.6)
	a.bob = move_toward(a.bob, 0.0, dt * 0.05)
	var yaw: float = sin(fa.age * 0.55 + a.phase) * 0.55
	var pitch: float = sin(fa.age * 0.37 + a.phase * 2.0) * 0.08
	var arms: float = 0.15
	match a.state:
		St.GROOM:
			yaw = 1.45 * (1.0 if number(a) % 2 == 0 else -1.0)
			pitch = 0.75 + sin(fa.age * 6.0) * 0.07 * clampf(sin(fa.age * 0.9) * 3.0, 0.0, 1.0)
		St.SIT:  # the bow, then the call with the bill to the sky
			yaw = 0.0
			pitch = 1.05 if a.t > 1.9 else -0.75
			arms = 0.3 if a.t > 1.9 else 0.8
		St.PECK:
			arms = 0.95 + 0.95 * sin(fa.age * 9.0)
			pitch = -0.2
		_:
			if fa._lumi_dist(a) < 7.0:
				fa._look_at_lumi(a, dt, 0.9)
				yaw = a.head_yaw
	a.head_yaw = lerpf(a.head_yaw, yaw, minf(dt * 3.5, 1.0))
	a.head_pitch = lerpf(a.head_pitch, pitch, minf(dt * 3.5, 1.0))
	a.tail = lerpf(a.tail, arms, minf(dt * 10.0, 1.0))
	if a.t > 0.0:
		return
	var r: float = fa._rng.randf()
	a.t = fa._rng.randf_range(2.5, 6.0)
	a.state = St.IDLE
	var lead: Fauna.Animal = _leader(fa, a)
	if lead != a and (lead.pos.distance_to(a.pos) > 3.2 or lead.state == St.WALK) and r < 0.75:
		# In file after the first one; a chick keeps close to it.
		var n: int = number(a)
		var spot: Vector3 = _free_near(fa, a, lead.target, 0.9 + 0.22 * n)
		if spot != Vector3.INF:
			a.target = spot
			a.state = St.WALK
			a.t = 0.0
		return
	if r < 0.30 or DevHooks.has("penguin-slides"):  # (dev: for clips)
		a.target = fa._wander_target(a, 5.0 if lead == a else 2.2)
		if a.target.distance_to(a.pos) > 0.4:
			a.state = St.WALK
			if a.target.distance_to(a.pos) > 3.2 and not is_chick(a) and fa._rng.randf() < 0.7:
				_start_slide(a, a.target)
				_others_slide(fa, a)
	elif r < 0.52:
		a.state = St.GROOM
		a.t = fa._rng.randf_range(3.0, 6.0)
	elif r < 0.62 and not is_chick(a):
		a.state = St.SIT
		a.t = 3.6
	elif r < 0.72:
		a.state = St.PECK
		a.t = 1.4


static func _leader(fa: Fauna, a: Fauna.Animal) -> Fauna.Animal:
	var first: Fauna.Animal = a
	for o: Fauna.Animal in fa.animals:
		if o.sp == a.sp and o.hex == a.hex and o.state != St.LEAVE and o.key < first.key:
			first = o
	return first


static func _free_near(fa: Fauna, a: Fauna.Animal, p: Vector3, r: float) -> Vector3:
	for k: int in 6:
		var ang: float = fa._rng.randf() * TAU
		var q: Vector3 = p + Vector3(cos(ang), 0, sin(ang)) * r
		q.y = fa._ground_y(q)
		if FaunaLife._path_ok(fa, a, q):
			return q
	return Vector3.INF


# --- The slide ----------------------------------------------------------------------------------

static func _start_slide(a: Fauna.Animal, to: Vector3) -> void:
	a.target = to
	a.state = St.WALK
	a.base = 0.001


## Now and then the next ones think it is a good idea too.
static func _others_slide(fa: Fauna, a: Fauna.Animal) -> void:
	for o: Fauna.Animal in fa.animals:
		if o == a or o.sp != a.sp or o.hex != a.hex or is_chick(o) or o.base > 0.0 or o.pitch > 0.0 or not (o.state in [St.IDLE, St.GROOM]):
			continue
		if fa._rng.randf() < 0.6:
			var to: Vector3 = a.target + (o.pos - a.pos)
			to.y = fa._ground_y(to)
			if FaunaLife._path_ok(fa, o, to):
				_start_slide(o, to)
				o.base = -fa._rng.randf_range(0.5, 1.8)  # a moment later (it stands meanwhile)
				o.t = 9.0


static func _slide(fa: Fauna, a: Fauna.Animal, dt: float) -> void:
	a.base += dt
	var down: float = smoothstep(0.0, DOWN_S, a.base)
	var on := Vector3(a.target.x - a.pos.x, 0.0, a.target.z - a.pos.z)
	var rise: float = 0.0
	if on.length() > 0.3:  # the belly lies along the slope
		on = on.normalized() * 0.3
		rise = atan((fa._ground_y(a.pos + on) - fa._ground_y(a.pos - on)) / 0.6)
	_lie_forward(a, down, rise)
	a.roll = move_toward(a.roll, 0.0, dt)
	a.gait = lerpf(a.gait, 0.10, minf(dt * 5.0, 1.0))
	a.phase += dt * 9.0  # paddling with feet and flippers
	a.tail = lerpf(a.tail, 1.9, minf(dt * 4.0, 1.0))
	a.head_yaw = lerpf(a.head_yaw, 0.0, minf(dt * 4.0, 1.0))
	var left: float = Vector2(a.target.x - a.pos.x, a.target.z - a.pos.z).length()
	var speed: float = SLIDE_S * smoothstep(0.1, 0.8, a.base) * clampf(left * 0.8 + 0.12, 0.0, 1.0)  # pushes off, runs out
	if fa._step(a, speed, dt, 0.12) or a.base > 9.0:
		a.base = 0.0
		a.target = a.pos
		a.home = a.pos


static func _lie_forward(a: Fauna.Animal, down: float, rise: float = 0.0) -> void:
	a.pitch = 1.46 * down
	a.bob = (CHICK_BELLY if is_chick(a) else BELLY) * a.size * sin(a.pitch)
	a.pitch -= clampf(rise, -0.6, 0.6) * down
	a.head_pitch = -0.95 * down


static func _get_up(a: Fauna.Animal, dt: float) -> void:
	var down: float = move_toward(a.pitch / 1.46, 0.0, dt / (DOWN_S * 1.8))
	_lie_forward(a, down)
	a.gait = move_toward(a.gait, 0.0, dt)
	if down <= 0.0:
		a.pitch = 0.0
		a.bob = 0.0
		a.state = St.PECK  # shakes its flippers
		a.t = 0.9


# --- The huddle ---------------------------------------------------------------------------------

## Its own place in its group's huddle: chicks in the middle, the rest round them.
static func _huddle_place(fa: Fauna, a: Fauna.Animal) -> Vector3:
	var beds: Dictionary = fa.get_meta("rime_beds", {})
	if not beds.has(a.hex):
		beds[a.hex] = _huddle_centre(fa, _leader(fa, a))
		fa.set_meta("rime_beds", beds)
	var c: Vector3 = beds[a.hex]
	if c == Vector3.INF:
		return Vector3.INF
	var n: int = number(a)
	@warning_ignore("integer_division")
	var chicks: int = int((FaunaRules.def(a.sp)["per_hex"] as Array)[1]) / 3
	@warning_ignore("integer_division")
	var k: int = n / 3 if is_chick(a) else chicks + n - n / 3
	var p: Vector3 = c + Vector3(cos(k * 2.39996), 0, sin(k * 2.39996)) * HUDDLE_M * 0.78 * sqrt(k + 0.4)
	p.y = fa._ground_y(p)
	return p


static func _huddle_centre(fa: Fauna, a: Fauna.Animal) -> Vector3:
	var tries: Array[Vector3] = []
	for w: Vector4 in warm_places(fa, a.pos, float(FaunaRules.def(a.sp).get("warm", 0.0))).slice(0, 4):
		for k: int in 4:
			var ang: float = fa._rng.randf() * TAU
			tries.append(Vector3(w.x, 0, w.z) + Vector3(cos(ang), 0, sin(ang)) * (w.w + 1.6 if w.w > 0.0 else 0.6))
	tries.append(a.pos)
	for k: int in 6:
		tries.append(fa._wander_target(a, 4.0))
	for p: Vector3 in tries:
		p.y = fa._ground_y(p)
		if FaunaRules.spot_ok(fa.world.field, fa._w(p), 0.9) and not fa._props_blocked(p, 0.95) and _open_way(fa, a.pos, p):
			return p
	return Vector3.INF


static func _open_way(fa: Fauna, from: Vector3, to: Vector3) -> bool:
	var n: int = maxi(1, int(from.distance_to(to) / 0.8))
	for i: int in range(1, n):
		var p: Vector3 = from.lerp(to, float(i) / n)
		if fa.world.field.is_water(fa._hex_at(p)) or not FaunaRules.spot_ok(fa.world.field, fa._w(p), 0.25) or fa.space.blocked(p, 0.2):
			return false
	return true


## Asleep on its feet, bill on its chest, shuffling a little closer now and then.
static func _huddled(fa: Fauna, a: Fauna.Animal, dt: float) -> void:
	a.act_t = 4.0  # nothing else to do tonight
	var c: Vector3 = (fa.get_meta("rime_beds", {}) as Dictionary).get(a.hex, Vector3.INF)
	var shy: bool = fa._lumi_dist(a) < 1.0 or (fa._lumi_speed > 3.0 and fa._lumi_dist(a) < 2.0)
	if not FaunaLife.bedtime(NIGHT, fa._night, true) or c == Vector3.INF:
		a.state = St.IDLE
		a.t = fa._rng.randf_range(0.5, 6.0)
		return
	var in_x: Vector3 = c - a.pos
	if Vector2(in_x.x, in_x.z).length() > 0.1:
		fa._face(a, in_x, dt, 1.2)
	a.gait = move_toward(a.gait, 0.0, dt)
	var nudge: float = clampf(sin(fa.age * 0.31 + a.phase) * 8.0 - 7.2, 0.0, 1.0)
	a.roll = lerpf(a.roll, sin(fa.age * 7.0) * 0.05 * nudge, minf(dt * 6.0, 1.0))
	a.bob = sin(fa.age * 1.1 + a.phase) * 0.003
	a.tail = lerpf(a.tail, 0.0, minf(dt * 3.0, 1.0))
	a.head_yaw = lerpf(a.head_yaw, 0.0 if not shy else a.head_yaw, minf(dt * 2.0, 1.0))
	a.head_pitch = lerpf(a.head_pitch, 0.95 if not shy else 0.0, minf(dt * 1.5, 1.0))
	if shy:
		fa._look_at_lumi(a, dt, 0.9)

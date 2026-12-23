extends WakeAct
## Birds that slept on the landmark take off as it moves, go round it once in a loose flock, and
## settle again: most on the landmark, a few on a roof or a post. One sleeps on a little longer and
## comes in last. The birds are the game's own (fauna/fauna_models.gd) and beat their wings as those
## do; how they fly is here: they are steered, and bank, beat and glide from what that asks of them.
## Opts: "kind"  "" (the bird this ground has: data/fauna.json), "gull", "pigeon", "sparrow",
##               "songbird", "heron", "crane"
##       "count" 0 (by kind)   "size" 1.0   "rounds" 1.0   "away" 0.3 the share that settles elsewhere

const STAYS: bool = true
const Spots = preload("res://planet/sites/wake/wake_spots.gd")
const SHADER: Shader = preload("res://art/shaders/fauna.gdshader")

## speed m/s, beats a second when it works hard, share of level flight spent gliding, flock, gap
## between two that sit (m), its call. Small birds are drawn a little large: they are seen from afar.
const KINDS: Dictionary = {
	"gull": {"speed": 9.0, "beat": 3.3, "glide": 0.6, "count": 8, "gap": 0.8, "size": 1.15, "call": "gull"},
	"pigeon": {"speed": 9.5, "beat": 5.6, "glide": 0.25, "count": 9, "gap": 0.5, "size": 1.25, "call": "coo"},
	"sparrow": {"speed": 8.0, "beat": 8.5, "glide": 0.35, "count": 12, "gap": 0.4, "size": 1.8, "call": "chirp"},
	"songbird": {"speed": 8.0, "beat": 8.0, "glide": 0.35, "count": 11, "gap": 0.4, "size": 1.8, "call": "song"},
	"heron": {"speed": 8.0, "beat": 2.1, "glide": 0.4, "count": 3, "gap": 2.2, "size": 1.0, "call": "heron"},
	"crane": {"speed": 8.5, "beat": 2.0, "glide": 0.5, "count": 4, "gap": 2.4, "size": 1.0, "call": ""},
}
const FALLBACK: String = "sparrow"
const G: float = 9.8
const MOST_S: float = 12.0
const ROUND_S: float = 4.8       # a wide ring is flown faster, up to over half as fast again
const LOOK_FAR_M: float = 45.0   # past this nobody sees a head turn

enum Do { SIT, WAIT, FLY, LAND }

class Bird:
	var do: int = Do.SIT
	var at := Vector3.ZERO
	var v := Vector3.ZERO
	var seat := Vector3.ZERO
	var yaw: float = 0.0
	var pitch: float = 0.0
	var roll: float = 0.0
	var phase: float = 0.0
	var gait: float = 0.0
	var spread: float = 0.0      # wings held up in a glide or a flare
	var wait: float = 0.0
	var t: float = 0.0
	var ring: float = 0.0        # its own radius and height on the way round
	var high: float = 0.0
	var gone: float = 0.0        # radians round so far
	var ang: float = 0.0
	var quick: float = 1.0
	var a := Vector3.ZERO        # the way down: from, speed there, seconds
	var va := Vector3.ZERO
	var down_s: float = 1.0
	var over := Vector3.ZERO
	var size: float = 1.0
	var head: float = 0.0
	var look: float = 0.0
	var next: float = 0.0
	var dip: float = 0.0
	var late: bool = false
	var off: float = 0.0         # how far to the side its seat lay a moment ago

var _birds: Array[Bird] = []
var _kind: String = FALLBACK
var _cfg: Dictionary = {}
var _sit: MultiMesh
var _fly: MultiMesh
var _rng := RandomNumberGenerator.new()
var _way: float = 1.0            # which way round
var _speed: float = 9.0
var _made: bool = false
var _over: bool = false
var _mid := Vector3.ZERO         # the ring's middle, act space
var _idle_t: float = 0.0


func begin() -> void:
	_watch()
	_come(false)


func rest() -> void:
	_watch()
	_come(true)


## A base that grows is built anew: the birds look for their seats again.
func _watch() -> void:
	var p: SitePrefab = purpose.sm.prefab(site)
	if p and not p.rebuilt.is_connected(_again):
		p.rebuilt.connect(_again)


func _again() -> void:
	var where: Dictionary = purpose.landmark(site)
	if not _made or where.is_empty():
		return
	for k: Node in get_children():
		k.queue_free()
	_birds.clear()
	_made = false
	_over = false
	foot = where["pos"]
	top = where["top"]
	up = where["up"]
	_come(true)


func seconds() -> float:
	return MOST_S


## The birds see to themselves: one still in the air when the moment is over comes down all the same.
func done() -> bool:
	return _over or t > MOST_S


## The bird the ground here has, by the same rules as the animals that walk about.
func _pick() -> String:
	var k: String = str(opt("kind", ""))
	if KINDS.has(k):
		return k
	var regs: Array[String] = FaunaRules.planet_regions(purpose.planet, site)
	var field: SphereField = world.get("field") as SphereField
	if field:
		regs.append_array(FaunaRules.regions(field.biome))
	for id: String in ["gull", "pigeon", "songbird", "sparrow"]:
		if FaunaRules.in_region(FaunaRules.def(id), regs):
			return id
	return FALLBACK


func _come(settled: bool) -> void:
	_kind = _pick()
	_cfg = KINDS[_kind]
	_rng.seed = 911 + site * 57
	var spots := Spots.new()
	spots.name = "Spots"
	add_child(spots)
	await get_tree().physics_frame  # bodies made this frame are not in the space yet
	await spots.scan(self, true)
	global_transform = spots.frame
	var n: int = int(opt("count", 0))
	if n <= 0:
		n = int(_cfg["count"])
	n = clampi(n, 1, 40)
	var gap: float = float(_cfg["gap"])
	var view: Vector3 = spots.inv * lumi.global_position if lumi and not settled else Vector3.FORWARD
	# Two sets of seats: where they sleep, and where they settle (some of those elsewhere).
	var sleep: Array[Vector3] = spots.seats(n, gap, view, _rng)
	n = sleep.size()
	var away: Array[Vector3] = spots.perches(roundi(n * clampf(float(opt("away", 0.3)), 0.0, 1.0)), gap * 1.5, 17.0, _rng)
	_rng.seed = 1733 + site * 91  # the same seats whether they flew here or were loaded
	var home: Array[Vector3] = spots.seats(n - away.size(), gap, Vector3.FORWARD, _rng)
	var settle: Array[Vector3] = []
	settle.append_array(away)  # the first up; the late one comes home to the landmark
	settle.append_array(home)
	n = mini(n, settle.size())
	var mean: float = 0.0
	for q: Vector3 in sleep:
		mean += q.y / maxf(1.0, sleep.size())
	_mid = Vector3(0, maxf(mean, spots.high * 0.62), 0)
	var ring: float = await _open_ring(spots, clampf(spots.reach + 1.5, 4.8, 6.2))
	_way = 1.0 if _rng.randf() < 0.5 else -1.0
	_speed = clampf(TAU * (ring + 0.8) / ROUND_S, float(_cfg["speed"]), float(_cfg["speed"]) * 1.6)
	_sit = _batch(_kind, n)
	_fly = _batch(_kind + "_fly", n)
	for i: int in n:
		var b := Bird.new()
		b.seat = settle[i]
		b.at = b.seat if settled else sleep[i]
		b.yaw = atan2(-b.at.x, -b.at.z) + _rng.randf_range(-0.9, 0.9)
		b.size = float(_cfg["size"]) * float(opt("size", 1.0)) * float(FaunaRules.def(_kind).get("scale", 1.0)) * _rng.randf_range(0.92, 1.06)
		b.phase = _rng.randf() * TAU
		b.quick = _rng.randf_range(0.94, 1.07)
		b.ring = ring + _rng.randf_range(-0.5, 2.2)
		b.high = _mid.y + _rng.randf_range(-0.9, 2.2)
		b.wait = 0.1 + 0.6 * float(i) / maxf(1.0, n) + _rng.randf() * 0.25
		b.next = _rng.randf_range(0.5, 5.0)
		b.do = Do.SIT if settled else Do.WAIT
		_birds.append(b)
	if n > 1 and not settled:
		var last: Bird = _birds[n - 1]
		last.late = true
		last.wait = 1.5
		last.ring += 1.0
	if DevHooks.has("wake-show"):
		print("[birds] %d x %s, %d ledges, %d settle elsewhere, ring %.1f m at %.1f m, ready after %.2f s, longest slice %.1f ms" % [n, _kind, spots.ledges.size(), away.size(), ring, _mid.y, t, spots.longest_ms])
	spots.queue_free()
	_made = true
	_over = settled or n == 0
	_draw()
	t = 0.0


## A radius with no building on the way round; the flock goes higher where there is none.
func _open_ring(spots: Spots, r: float) -> float:
	for up_m: int in 6:
		for wide: float in [0.0, 1.5, 3.0, 5.0]:
			var ok: bool = true
			for k: int in 18:
				var a := Vector3(cos(TAU * k / 18.0), 0, sin(TAU * k / 18.0)) * (r + wide + 0.8)
				var b := Vector3(cos(TAU * (k + 1) / 18.0), 0, sin(TAU * (k + 1) / 18.0)) * (r + wide + 0.8)
				if not spots.clear_way(_mid + a, _mid + b) or not spots.clear_way(_mid + a - Vector3(0, 1.2, 0), _mid + b - Vector3(0, 1.2, 0)):
					ok = false
					break
			if ok:
				return r + wide
			await spots._breath()
		_mid.y += 1.5
	return r


func _batch(id: String, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true  # without them the shader's COLOR is 0 in the Compatibility renderer
	mm.mesh = FaunaModels.mesh(id)
	mm.instance_count = n
	for i: int in n:
		mm.set_instance_color(i, Color.WHITE)
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.name = id
	mi.multimesh = mm
	mi.layers = 1 | FaunaRig.LAYER
	mi.custom_aabb = AABB(Vector3(-32, -4, -32), Vector3(64, _mid.y + 24.0, 64))
	mi.visibility_range_end = 130.0
	if Fauna.is_rigged(mm.mesh):
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		var pal := PackedVector3Array()
		for k: int in 8:
			pal.append(Vector3.ONE)
		mat.set_shader_parameter("coats", pal)
		mi.material_override = mat
	add_child(mi)
	return mm


# --- Flying ---------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if _over:
		_idle(dt)
	elif _made:
		_go(minf(dt, 0.05))


func _go(dt: float) -> void:
	var up_there: int = 0
	for b: Bird in _birds:
		b.t += dt
		match b.do:
			Do.WAIT:
				_stir(b, dt)
			Do.FLY:
				_round(b, dt)
			Do.LAND:
				_come_down(b, dt)
			_:
				_sit_still(b, dt)
		if b.do != Do.SIT:
			up_there += 1
	_draw()
	_over = up_there == 0
	if _over and DevHooks.has("wake-show"):
		print("[birds] all down after %.1f s" % t)


## Awake: the head comes up and turns, then a crouch, then a jump into the air.
func _stir(b: Bird, dt: float) -> void:
	var left: float = b.wait - b.t
	b.head = lerpf(b.head, sin(b.t * 5.0 + b.phase) * 0.8, minf(1.0, dt * 8.0))
	b.dip = smoothstep(0.22, 0.02, left)
	if left > 0.0:
		return
	b.do = Do.FLY
	b.t = 0.0
	b.dip = 0.0
	b.head = 0.0
	b.phase = PI * 0.5   # wings up: the first stroke is down
	b.ang = atan2(b.at.z, b.at.x) if Vector2(b.at.x, b.at.z).length() > 0.4 else _rng.randf() * TAU
	b.gone = 0.0
	b.off = TAU
	var out: Vector3 = Vector3(cos(b.ang), 0, sin(b.ang))
	b.v = out * 2.2 + Vector3(-sin(b.ang), 0, cos(b.ang)) * _way * 1.2 + Vector3(0, 3.4, 0)
	b.at.y += 0.06
	if b == _birds[0] or b.late:
		if not sound("wake_birds_up", to_global(b.at), 1.0 if not b.late else 1.15, -4.0 if not b.late else -10.0):
			sound("flutter", to_global(b.at), 0.9 if not b.late else 1.1, -8.0 if not b.late else -12.0)


## Round the landmark on its own ring, chasing a place ahead of it.
func _round(b: Bird, dt: float) -> void:
	var was: float = b.ang
	b.ang = atan2(b.at.z, b.at.x)
	b.gone += wrapf(b.ang - was, -PI, PI) * _way
	var speed: float = _speed * b.quick * smoothstep(-0.7, 1.1, b.t)
	var ahead: float = b.ang + _way * clampf(3.4 / b.ring, 0.25, 0.7)
	var r: float = b.ring + sin(b.t * 0.9 + b.quick * 40.0) * 0.6
	var to := Vector3(cos(ahead) * r, b.high + sin(b.t * 1.1 + b.quick * 70.0) * 0.5, sin(ahead) * r) - b.at
	# Loose: each keeps off the two or three nearest.
	for o: Bird in _birds:
		if o != b and o.do == Do.FLY:
			var d: Vector3 = b.at - o.at
			var l: float = d.length()
			if l < 1.6 and l > 0.01:
				to += d / l * (1.6 - l) * 1.5
	_steer(b, to.normalized() * speed, 3.2, dt)
	var round_: float = TAU * float(opt("rounds", 1.0)) - (2.0 if b.late else 1.4)
	if Vector2(b.seat.x, b.seat.z).length() > b.ring:
		round_ -= 1.6  # a roof is left for on the way past
	if b.gone > round_ and _faces_seat(b) or b.gone > round_ + TAU or b.t > ROUND_S * 2.2:
		_turn_in(b)


## Whether now is the time to turn in: its seat lies as straight ahead as it will on this way round.
func _faces_seat(b: Bird) -> bool:
	var to := Vector2(b.seat.x - b.at.x, b.seat.z - b.at.z)
	var off: float = absf(Vector2(b.v.x, b.v.z).angle_to(to))
	var past: bool = off > b.off and (off < 1.5 or b.gone > TAU and off < 2.2)
	b.off = off
	return off < 0.35 or past


func _steer(b: Bird, want: Vector3, hard: float, dt: float) -> void:
	var was: Vector3 = b.v
	b.v = b.v.lerp(want, 1.0 - exp(-hard * dt))
	b.at += b.v * dt
	_pose_from(b, (b.v - was) / maxf(dt, 0.001), dt)


## Bank, pitch and wing beats from the push the flight needs.
func _pose_from(b: Bird, push: Vector3, dt: float) -> void:
	var flat := Vector3(b.v.x, 0, b.v.z)
	var speed: float = flat.length()
	if speed > 0.4:
		b.yaw = lerp_angle(b.yaw, atan2(-b.v.x, -b.v.z), 1.0 - exp(-9.0 * clampf(speed / 5.0, 0.2, 1.0) * dt))
	var right := Vector3(cos(b.yaw), 0, -sin(b.yaw))
	b.roll = lerpf(b.roll, clampf(-atan(push.dot(right) / G), -0.95, 0.95), 1.0 - exp(-5.0 * dt))
	b.pitch = lerpf(b.pitch, clampf(atan2(b.v.y, maxf(speed, 2.0)) * 0.7, -0.6, 0.75), 1.0 - exp(-6.0 * dt))
	# Work: climbing and speeding up. A bird with none to do glides, in spells of its own.
	var work: float = clampf(0.45 + b.v.y * 0.28 + push.dot(flat.normalized()) * 0.08, 0.0, 1.0)
	var spell: float = sin(b.t * 2.3 + b.quick * 90.0) * 0.5 + 0.5
	if work < 0.62 and spell < float(_cfg["glide"]):
		work = 0.0
	_beat(b, work, dt)


func _beat(b: Bird, work: float, dt: float) -> void:
	b.gait = lerpf(b.gait, 0.06 if work <= 0.0 else 0.55 + 0.45 * work, 1.0 - exp(-7.0 * dt))
	b.spread = lerpf(b.spread, 1.1 if work <= 0.0 else 0.2, 1.0 - exp(-5.0 * dt))
	b.phase += dt * TAU * float(_cfg["beat"]) * b.quick * (0.35 if work <= 0.0 else 0.72 + 0.28 * work)


## Leaves the ring for its seat: first a place out from and over it, then down onto it.
func _turn_in(b: Bird) -> void:
	b.do = Do.LAND
	b.t = 0.0
	b.a = b.at
	b.va = b.v
	var out := Vector3(b.seat.x, 0, b.seat.z)
	var from := Vector3(b.at.x, 0, b.at.z)
	out = from.normalized() if out.length() < 1.0 else (out.normalized() * 0.6 + from.normalized() * 0.4).normalized()
	if from.distance_to(b.seat * Vector3(1, 0, 1)) > 9.0 and Vector2(b.seat.x, b.seat.z).length() > 7.0:  # a roof, come at from the ring
		out = (from - Vector3(b.seat.x, 0, b.seat.z)).normalized()
	b.over = b.seat + out * 1.7 + Vector3(0, 1.0, 0)
	var far: float = b.a.distance_to(b.over)
	b.down_s = maxf(0.7, far / (_speed * 0.75))


const FLARE_S: float = 0.6

func _come_down(b: Bird, dt: float) -> void:
	var was_v: Vector3 = b.v
	var slow: Vector3 = (b.seat - b.over).normalized() * 3.2
	if b.t < b.down_s:
		var k: float = b.t / b.down_s
		var p: Vector3 = _curve(b.a, b.va * b.down_s, b.over, slow * b.down_s, k)
		b.v = (p - b.at) / maxf(dt, 0.001)
		b.at = p
		_pose_from(b, ((b.v - was_v) / maxf(dt, 0.001)).limit_length(14.0), dt)
		if k > 0.75:
			b.pitch = lerpf(b.pitch, 0.35, 1.0 - exp(-6.0 * dt))
		return
	# The flare: body up, wings wide and quick, feet down onto the seat from just above.
	var f: float = clampf((b.t - b.down_s) / FLARE_S, 0.0, 1.0)
	b.at = _curve(b.over, slow * FLARE_S, b.seat, Vector3(0, -0.5, 0) * FLARE_S, f)
	b.roll = lerpf(b.roll, 0.0, 1.0 - exp(-9.0 * dt))
	b.pitch = lerpf(b.pitch, 0.85 * (1.0 - smoothstep(0.75, 1.0, f)), 1.0 - exp(-10.0 * dt))
	b.gait = lerpf(b.gait, 0.95, 1.0 - exp(-10.0 * dt))
	b.spread = lerpf(b.spread, 0.9, 1.0 - exp(-8.0 * dt))
	b.phase += dt * TAU * float(_cfg["beat"]) * 1.15
	if f >= 1.0:
		b.do = Do.SIT
		b.at = b.seat
		b.t = 0.0
		b.dip = 1.0
		b.roll = 0.0
		b.pitch = 0.0
		if b.late:
			_shuffle(b)
			if str(_cfg["call"]) != "":
				sound(str(_cfg["call"]), to_global(b.at), 1.0, -9.0)


## The last one in: those beside it look round.
func _shuffle(late: Bird) -> void:
	for o: Bird in _birds:
		if o != late and o.do == Do.SIT and o.at.distance_to(late.at) < 4.0:
			var to: Vector3 = late.at - o.at
			o.look = clampf(wrapf(atan2(-to.x, -to.z) - o.yaw, -PI, PI), -1.4, 1.4)
			o.next = 1.6
			o.dip = 0.5


static func _curve(p0: Vector3, m0: Vector3, p1: Vector3, m1: Vector3, k: float) -> Vector3:
	var k2: float = k * k
	var k3: float = k2 * k
	return p0 * (2.0 * k3 - 3.0 * k2 + 1.0) + m0 * (k3 - 2.0 * k2 + k) + p1 * (3.0 * k2 - 2.0 * k3) + m1 * (k3 - k2)


# --- Sitting --------------------------------------------------------------------------------------

## A turn of the head now and then, quick, and still between.
func _sit_still(b: Bird, dt: float) -> void:
	b.dip = maxf(0.0, b.dip - dt * 3.0)
	b.next -= dt
	if b.next <= 0.0:
		b.next = _rng.randf_range(1.5, 7.0)
		b.look = _rng.randf_range(-1.2, 1.2)
	b.head = lerpf(b.head, b.look, 1.0 - exp(-11.0 * dt))


## Afterwards: only the heads, ten times a second, and only with someone near.
func _idle(dt: float) -> void:
	_idle_t += dt
	if _idle_t < 0.1:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(global_position) < LOOK_FAR_M:
		for b: Bird in _birds:
			_sit_still(b, _idle_t)
		_draw()
	_idle_t = 0.0


func _draw() -> void:
	var s: int = 0
	var f: int = 0
	for b: Bird in _birds:
		if b.do == Do.SIT or b.do == Do.WAIT:
			var sq: float = b.dip * 0.16
			_sit.set_instance_transform(s, Transform3D(Basis(Vector3.UP, b.yaw) * Basis.from_scale(Vector3(1.0 + sq * 0.4, 1.0 - sq, 1.0 + sq * 0.4) * b.size), b.at))
			_sit.set_instance_custom_data(s, Fauna.pack_custom(0.0, 0.0, b.head, -0.05 + 0.25 * b.dip, 0, 0.0))
			s += 1
		else:
			# YXZ: turned to its way, nose up, then banked about its own length.
			var turned := Basis(Vector3.UP, b.yaw) * Basis(Vector3.RIGHT, b.pitch) * Basis(Vector3.BACK, b.roll)
			# The body rises and sinks against its own wings.
			var bob: float = -sin(b.phase) * 0.035 * b.gait * b.size
			_fly.set_instance_transform(f, Transform3D(turned.scaled_local(Vector3.ONE * b.size), b.at + Vector3(0, bob, 0)))
			_fly.set_instance_custom_data(f, Fauna.pack_custom(b.phase, b.gait, 0.0, 0.0, 0, b.spread))
			f += 1
	_sit.visible_instance_count = s
	_fly.visible_instance_count = f

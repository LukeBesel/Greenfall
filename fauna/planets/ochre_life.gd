class_name OchreLife
extends RefCounted
## What Ochre's own animals do that the shared kinds in fauna.gd do not: the jerboa crosses the ground
## in single long leaps, a covey of sandgrouse runs together before it flies, and the gazelles lie
## down while both suns are high (life "sleep": "heat", one in four stays up to keep watch).
## Hooks: update() in Fauna._update, dark() in FaunaLife. Species: data/planets/ochre/fauna.json.

const KINDS: Array[String] = ["jerboa", "sandgrouse"]

## Leaps: metres long, metres high, seconds in the air, seconds on the ground between two.
const HOP := {"len": 0.5, "high": 0.13, "air": 0.3, "rest": 0.12}
const LEAP := {"len": 1.25, "high": 0.3, "air": 0.38, "rest": 0.05}
const JERBOA_SHY_M: float = 3.2

const COVEY_WARY_M: float = 7.5  # Lumi walking nearer than this: they run
const COVEY_FLY_M: float = 3.6  # ... than this: they fly (Fauna._update_bird)
const COVEY_GAP_M: float = 0.5  # between two birds that land
const COVEY_RUN: float = 1.7
const COVEY_LOOSE_M: float = 2.4  # further than this from the first bird: it runs to catch up


## True when it moved the animal and the shared kind should not.
static func update(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	if a.like == "jerboa":
		_jerboa(fa, a, dt)
		return true
	return _covey(fa, a, dt)


## How high the suns stand, 0..1: 1 from late morning to early afternoon (day length 1, noon 0.5).
static func heat(time_of_day: float) -> float:
	return 1.0 - smoothstep(0.09, 0.15, absf(time_of_day - 0.5))


## The amount FaunaLife.bedtime compares: the night's, or for "heat" the heat's.
static func dark(fa: Fauna, a: Fauna.Animal) -> float:
	if str(a.life.get("sleep", "")) != "heat":
		return fa._night
	var sky: Node = fa.world.get("sky_director")
	if sky == null or keeps_watch(a.key):
		return 0.0
	return heat(float(sky.get("time_of_day")))


## The first of every four in a herd stays on its feet. key: "gazelle|hex|number".
static func keeps_watch(key: String) -> bool:
	return int(key.get_slice("|", 2)) % 4 == 0


# --- Jerboa -------------------------------------------------------------------------------------

## a.base: how far into the leap (0..1 in the air, on to 1 + the pause on the ground); a.wet: where
## this leap comes down. It runs in zigzags: every leap goes off to one side of the way.
static func _jerboa(fa: Fauna, a: Fauna.Animal, dt: float) -> void:
	if a.state != Fauna.St.FLEE and fa._scared(a, JERBOA_SHY_M):
		a.state = Fauna.St.FLEE
		a.target = fa._flee_target(a, 8.0)
		a.t = 4.0
		a.base = 0.0
		a.wet = Vector3.ZERO
	a.phase = PI * 0.5  # the shader's swing is a.gait alone: feet back and tail up (+), feet forward (-)
	if a.state == Fauna.St.FLEE or a.state == Fauna.St.WALK:
		var g: Dictionary = LEAP if a.state == Fauna.St.FLEE else HOP
		if a.wet == Vector3.ZERO:
			if a.pos.distance_to(a.target) < 0.35 or (a.state == Fauna.St.FLEE and a.t <= 0.0):
				if a.state == Fauna.St.FLEE:
					a.home = a.pos
				_sit(fa, a, dt)
				a.state = Fauna.St.IDLE
				a.t = fa._rng.randf_range(1.0, 4.0)
				return
			a.wet = _lands(fa, a, float(g["len"]))
			a.base = 0.0
		a.base += dt / float(g["air"])
		var k: float = minf(a.base, 1.0)
		if a.base < 1.0:
			var goal: Vector3 = a.target
			a.target = a.wet
			fa._step(a, float(g["len"]) / float(g["air"]), dt, 0.02)
			if a.target != a.wet:  # a thin prop in the way stopped it
				goal = a.pos
			a.target = goal
		a.bob = 4.0 * float(g["high"]) * k * (1.0 - k) * a.size
		a.gait = lerpf(1.0, -0.35, k) if k < 1.0 else lerpf(a.gait, 0.0, minf(dt * 14.0, 1.0))
		a.pitch = lerpf(-0.4, 0.3, k) if k < 1.0 else lerpf(a.pitch, 0.0, minf(dt * 14.0, 1.0))
		a.head_pitch = lerpf(a.head_pitch, 0.0, minf(dt * 6.0, 1.0))
		fa._relax_head(a, dt)
		if a.base >= 1.0 + float(g["rest"]) / float(g["air"]):
			a.wet = Vector3.ZERO
		return
	a.wet = Vector3.ZERO
	_sit(fa, a, dt)
	if a.t <= 0.0:
		var r: float = fa._rng.randf()
		if r < 0.55:
			a.state = Fauna.St.WALK
			a.target = fa._wander_target(a, 5.0)
		else:
			a.state = Fauna.St.GRAZE if r < 0.85 else Fauna.St.IDLE
			a.t = fa._rng.randf_range(1.5, 5.0)


## Upright and looking about, or bent over a seed it turns in its hands.
static func _sit(fa: Fauna, a: Fauna.Animal, dt: float) -> void:
	var eats: bool = a.state == Fauna.St.GRAZE
	a.bob = lerpf(a.bob, 0.0, minf(dt * 14.0, 1.0))
	a.gait = lerpf(a.gait, 0.0, minf(dt * 10.0, 1.0))
	a.pitch = lerpf(a.pitch, 0.22 if eats else -0.06, minf(dt * 5.0, 1.0))
	a.head_pitch = lerpf(a.head_pitch, 0.55 + 0.05 * sin(fa.age * 14.0) if eats else -0.05, minf(dt * 6.0, 1.0))
	if not eats and fa._lumi_dist(a) < 9.0:
		fa._look_at_lumi(a, dt, 0.8)
	else:
		a.head_yaw = lerpf(a.head_yaw, 0.0 if eats else 0.7 * signf(sin(fa.age * 0.9 + float(a.hex % 7))), minf(dt * 7.0, 1.0))


static func _lands(fa: Fauna, a: Fauna.Animal, ln: float) -> Vector3:
	var to: Vector3 = a.target - a.pos
	to.y = 0.0
	var d: float = to.length()
	if d < ln * 1.3:
		return a.target
	var swing: float = fa._rng.randf_range(0.35, 0.75) * (1.0 if fa._rng.randf() < 0.5 else -1.0) * (1.0 if a.state == Fauna.St.FLEE else 0.5)
	for turn: float in [swing, -swing, 0.0]:
		var p: Vector3 = a.pos + (to / d).rotated(Vector3.UP, turn) * ln
		if FaunaRules.spot_ok(fa.world.field, fa._w(p), 0.2) and not fa.space.blocked(p, 0.2):
			p.y = fa._ground_y(p)
			return p
	return a.pos + to / d * ln


# --- Sandgrouse ---------------------------------------------------------------------------------

## The covey's running. Flying, pecking and short steps stay with Fauna._update_bird. a.base: 1 while
## it runs. (FaunaLife keeps a.home on the covey's first bird: "herd" in its data.)
static func _covey(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	if a.state in [Fauna.St.FLY, Fauna.St.SOAR, Fauna.St.PERCH]:
		a.base = 0.0
		return false
	if fa._scared(a, COVEY_FLY_M):
		a.base = 0.0
		fa._take_off(a, true)
		_land_apart(fa, a)
		return true
	var wary: bool = fa._lumi_speed > 0.4 and fa._lumi_dist(a) < COVEY_WARY_M
	if a.base > 0.0:
		var there: bool = fa._step(a, COVEY_RUN * (0.9 + 0.2 * fposmod(float(hash(a.key)) * 0.001, 1.0)), dt, 0.12)
		a.phase += dt * 21.0
		a.gait = lerpf(a.gait, 0.75, minf(dt * 9.0, 1.0))
		a.head_pitch = lerpf(a.head_pitch, 0.12, minf(dt * 6.0, 1.0))
		fa._relax_head(a, dt)
		if there or a.t <= -4.0:
			a.base = 0.0
			a.state = Fauna.St.IDLE  # heads up, all looking
			a.t = fa._rng.randf_range(0.4, 1.6)
		return true
	if wary:
		var away: Vector3 = a.pos - fa._lumi_pos
		away.y = 0.0
		return _runs_to(fa, a, a.pos + away.normalized().rotated(Vector3.UP, fa._rng.randf_range(-0.25, 0.25)) * fa._rng.randf_range(2.0, 3.0))
	if a.pos.distance_to(a.home) > COVEY_LOOSE_M:
		return _runs_to(fa, a, a.home + (a.pos - a.home).normalized().rotated(Vector3.UP, fa._rng.randf_range(-0.8, 0.8)) * fa._rng.randf_range(0.5, 1.3))
	if a.t <= 0.0 and a.state != Fauna.St.WALK and fa._rng.randf() < 0.1 and str(a.key).ends_with("|0"):
		return _runs_to(fa, a, fa._wander_target(a, 5.0))  # the first bird moves on, the others follow
	return false


## The covey comes down round the first bird's landing spot, every bird on ground of its own.
static func _land_apart(fa: Fauna, a: Fauna.Animal) -> void:
	var taken: Array[Vector3] = []
	var mid: Vector3 = a.target
	for o: Fauna.Animal in fa.animals:
		if o.sp != a.sp or o.state != Fauna.St.FLY or o.target.distance_to(mid) > 2.5:
			continue
		for k: int in 40:
			var n: float = float(k)
			var p: Vector3 = mid + Vector3.FORWARD.rotated(Vector3.UP, n * 2.4) * 0.55 * sqrt(n)
			if taken.any(func(q: Vector3) -> bool: return Vector2(q.x - p.x, q.z - p.z).length() < COVEY_GAP_M):
				continue
			if FaunaRules.spot_ok(fa.world.field, fa._w(p), 0.3) and not fa._props_blocked(p, 0.15):
				p.y = fa._ground_y(p)
				o.target = p
				break
		taken.append(o.target)


static func _runs_to(fa: Fauna, a: Fauna.Animal, to: Vector3) -> bool:
	if fa.age < a.try_at or to.distance_to(a.pos) < 0.4 or not FaunaRules.spot_ok(fa.world.field, fa._w(to), 0.3) or fa.space.blocked(to, 0.25):
		return false
	if not fa._line_clear(a.pos, to + (to - a.pos).normalized() * 0.4):  # a wall: it would run on the spot
		a.try_at = fa.age + 0.4  # and it does not ask again in every frame
		return false
	to.y = fa._ground_y(to)
	a.target = to
	a.state = Fauna.St.WALK
	a.t = 0.0
	a.base = 1.0
	return true

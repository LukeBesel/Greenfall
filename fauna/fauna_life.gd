class_name FaunaLife
extends RefCounted
## What an animal does with its day besides standing, walking and eating: it sleeps at night (or by
## day), goes to the water to drink, chases a companion, keeps to its herd and bolts with it, comes a
## little closer when Lumi stands still, and steps out of a robot's way. A species has these through
## "life" in its data (data/fauna.json, data/planets/<id>/fauna.json); without it nothing here runs.
##
##   sleep  "night" or "day": when it sleeps          lie     metres its body sinks lying down (size 1)
##   drink  chance, at each choice, of a drink        play    chance of a chase with one of its own kind
##   watch  chance of coming to look at a still Lumi  watch_m how close it then comes
##   herd   true: keeps near the first of its group and runs when that group runs
##   shy    metres at which a sleeper wakes for Lumi  run     metres a second in a chase
##
## One call a frame an animal is updated in (Fauna._update). It either poses the animal itself (true)
## or sets a target and lets the kind's own update walk there (false). `act` on the animal says what
## it is doing: "" (its kind's own life), "to_sleep", "sleep", "to_drink", "drink", "to_watch",
## "watch", "flee_play", "chase", "aside".

const BUSY: Array[int] = [Fauna.St.FLEE, Fauna.St.FLY, Fauna.St.SOAR, Fauna.St.LEAVE, Fauna.St.PET, Fauna.St.FOLLOW]
const NONE: Array[String] = ["school", "swarm", "drift", "surfacer", "soarer"]  # kinds with no such habits
const CHOOSE_S := Vector2(5.0, 11.0)  # seconds between two choices
const LOOK_S: float = 0.4  # seconds between two looks at the herd and the robots
const WATER_M: float = 13.0  # how far it goes for a drink
const PLAY_S: float = 5.0
const ROBOT_M: float = 1.7  # a robot nearer than this makes it step aside
const ROBOT_LOOK_M: float = 6.0
const NIGHT_IN: float = 0.62  # night amount at which day animals lie down
const NIGHT_OUT: float = 0.38  # ... and get up again
const VOICE_M: float = 26.0
const VOICE_GAP_S: float = 14.0  # between any two animals' own voices


## True when it has posed the animal and the kind's own update should not run.
static func step(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	var l: Dictionary = a.life
	if a.act != "sleep":
		_voice(fa, a)
	if l.is_empty() or a.block != Vector2i.MAX or a.kind in NONE:
		return false
	if a.fed_t > 0.0 and a.act != "":
		end(a)  # crumbs come first
	settle(a, dt)
	a.act_t -= dt
	a.look_t -= dt
	if a.state in BUSY:
		if a.act != "":
			end(a)
		return false
	if a.act == "sleep":
		return _sleep(fa, a, dt)
	if a.look_t <= 0.0:
		a.look_t = LOOK_S * fa._rng.randf_range(0.8, 1.2)
		if bool(l.get("herd", false)) and _herd(fa, a):
			return false
		if _robot(fa, a):
			return false
	match a.act:
		"":
			if a.robot != Vector3.INF and a.state == Fauna.St.IDLE:  # it only turns its head
				var way: Vector3 = a.robot - a.pos
				a.head_yaw = lerpf(a.head_yaw, clampf(wrapf(atan2(-way.x, -way.z) - a.yaw, -PI, PI), -1.1, 1.1), minf(dt * 6.0, 1.0))
			if a.act_t <= 0.0 and a.fed_t <= 0.0:
				a.act_t = fa._rng.randf_range(CHOOSE_S.x, CHOOSE_S.y)
				_choose(fa, a)
			return false
		"drink":
			return _drink(fa, a, dt)
		"watch":
			return _watch(fa, a, dt)
		"flee_play", "chase":
			return _play(fa, a, dt)
	# On its way somewhere: its kind walks it there and stops walking when it arrives.
	if a.act == "to_watch" and (fa._lumi_speed > 1.4 or fa._still_t <= 0.0):
		end(a)
		return false
	if a.state == Fauna.St.WALK and a.act_t > 0.0:
		return false
	_arrive(fa, a)
	return false


## Back to its kind's own life.
static func end(a: Fauna.Animal) -> void:
	a.act = ""
	a.act_t = 4.0
	a.mate = null
	a.wet = Vector3.ZERO
	if a.state == Fauna.St.SLEEP:
		a.state = Fauna.St.IDLE
		a.t = 1.5


## What sleep or a look left in its pose goes: most kinds never set these back themselves.
static func settle(a: Fauna.Animal, dt: float) -> void:
	if a.act == "sleep" or a.act == "watch":
		return
	if a.bob < 0.0:
		a.bob = lerpf(a.bob, 0.0, minf(dt * 3.0, 1.0))
	if a.kind != "cat" and (a.state != Fauna.St.IDLE or (a.robot == Vector3.INF and a.kind in ["hopper", "frog", "skitter"])):
		a.head_yaw = lerpf(a.head_yaw, 0.0, minf(dt * 3.0, 1.0))


## Is it this species' time to sleep? (Pure.) asleep: it sleeps now, and gets up a little later.
static func bedtime(l: Dictionary, night: float, asleep: bool) -> bool:
	match str(l.get("sleep", "")):
		"night":
			return night > (NIGHT_OUT if asleep else NIGHT_IN)
		"day":
			return night < (1.0 - NIGHT_OUT if asleep else 1.0 - NIGHT_IN)
	return false


static func _go(a: Fauna.Animal, act: String, to: Vector3, limit_s: float) -> void:
	a.act = act
	a.act_t = limit_s
	a.mate = null
	a.target = to
	a.state = Fauna.St.WALK


static func _choose(fa: Fauna, a: Fauna.Animal) -> void:
	var l: Dictionary = a.life
	if bedtime(l, fa._night, false):
		if a.perch or a.kind == "swim":
			a.act = "sleep"
		else:
			_go(a, "to_sleep", fa._wander_target(a, 3.0), 12.0)
		return
	if a.perch or a.kind == "swim":
		return
	var r: float = fa._rng.randf()
	var dl: float = fa._lumi_dist(a)
	var watch: float = float(l.get("watch", 0.0))
	if watch > 0.0 and fa._still_t > 2.0 and dl < 14.0 and dl > float(l.get("watch_m", 3.0)) + 0.8 and r < watch:
		var to: Vector3 = fa._lumi_pos + (a.pos - fa._lumi_pos).normalized() * float(l.get("watch_m", 3.0))
		to.y = fa._ground_y(to)
		if _path_ok(fa, a, to):
			_go(a, "to_watch", to, 14.0)
			return
	r = fa._rng.randf()
	if r < float(l.get("drink", 0.0)):
		var spot: Vector3 = water_spot(fa, a)
		if spot != Vector3.INF:
			_go(a, "to_drink", spot, 26.0)
			return
	r = fa._rng.randf()
	if r < float(l.get("play", 0.0)):
		var o: Fauna.Animal = _friend(fa, a)
		if o:
			a.act = "flee_play"
			o.act = "chase"
			a.mate = o
			o.mate = a
			a.act_t = PLAY_S * fa._rng.randf_range(0.8, 1.5)
			o.act_t = a.act_t
			a.target = a.pos
			o.target = o.pos


static func _arrive(fa: Fauna, a: Fauna.Animal) -> void:
	match a.act:
		"to_sleep":
			a.act = "sleep"
		"to_drink":
			if _wet_way(fa, a.pos) == Vector3.ZERO:
				end(a)
				return
			a.act = "drink"
			a.act_t = fa._rng.randf_range(4.0, 8.0)
		"to_watch":
			a.act = "watch"
			a.act_t = fa._rng.randf_range(5.0, 11.0)
		_:
			end(a)


# --- Sleep --------------------------------------------------------------------------------------

static func _sleep(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	var l: Dictionary = a.life
	var shy: float = float(l.get("shy", 2.6))
	var dl: float = fa._lumi_dist(a)
	var woken: bool = dl < shy * 0.6 or (fa._lumi_speed > 3.0 and dl < shy * 1.6)
	if a.perch and a.pos.y - fa._ground_y(a.pos) > 2.2:
		woken = false
	if woken or not bedtime(l, fa._night, true):
		end(a)
		a.act_t = 12.0 if woken else fa._rng.randf_range(2.0, 6.0)
		return false
	var bird: bool = a.kind in ["bird", "heron", "swim"]
	if not a.perch and a.kind != "swim":
		a.state = Fauna.St.TUCK if a.like == "mossback" else Fauna.St.SLEEP
	elif a.kind == "swim":
		a.state = Fauna.St.SWIM  # not tail up
	var k: float = minf(dt * 1.6, 1.0)
	a.gait = lerpf(a.gait, 0.0, k)
	a.tail = lerpf(a.tail, 0.0, k)
	a.roll = lerpf(a.roll, 0.0, k)
	a.head_yaw = lerpf(a.head_yaw, 1.75 if bird else 0.5, k)  # a bird turns its bill into its back
	a.head_pitch = lerpf(a.head_pitch, 0.25 if bird else float(l.get("nod", 0.5)), k)
	if a.kind == "swim":
		a.phase += dt * 1.2
		a.bob = sin(a.phase) * 0.006
		a.pos.y = fa._water_y(a.pos) - 0.005
	else:
		a.bob = lerpf(a.bob, (-float(l.get("lie", 0.0)) + sin(fa.age * 1.3 + a.phase) * 0.004) * a.size, k)
	return true


# --- Water --------------------------------------------------------------------------------------

## A free place on dry clean ground at the water's edge within WATER_M, or Vector3.INF.
static func water_spot(fa: Fauna, a: Fauna.Animal) -> Vector3:
	var f: HexField = fa.world.field
	var turn: float = fa._rng.randf() * TAU
	for k: int in 12:
		var way := Vector3(cos(turn + TAU * k / 12.0), 0, sin(turn + TAU * k / 12.0))
		var d: float = 2.0
		while d <= WATER_M:
			var h: int = fa._hex_at(a.pos + way * d)
			if h < 0:
				break
			if f.is_water(h):
				# Back to the last dry metre before it.
				var p: Vector3 = a.pos + way * d
				for i: int in 12:
					p -= way * 0.25
					if not f.is_water(fa._hex_at(p)):
						break
				p -= way * (0.15 + FaunaSpace.radius_of(a.sp, a.kind) * a.size)
				p.y = fa._ground_y(p)
				if _path_ok(fa, a, p):
					return p
				break
			d += 1.0
	return Vector3.INF


static func _path_ok(fa: Fauna, a: Fauna.Animal, to: Vector3) -> bool:
	var f: HexField = fa.world.field
	if not FaunaRules.spot_ok(f, fa._w(to), 0.3) or not fa.spot_free(to, a.sp, a.kind, a, a.size):
		return false
	var n: int = maxi(1, int(a.pos.distance_to(to) / 1.2))
	for i: int in range(1, n + 1):
		var p: Vector3 = a.pos.lerp(to, float(i) / n)
		if f.is_water(fa._hex_at(p)) or not FaunaRules.spot_ok(f, fa._w(p), 0.25) or fa.space.blocked(p, FaunaSpace.radius_of(a.sp, a.kind) * a.size * 0.7):
			return false
	return true


## The direction of the nearest water within a stride, or ZERO.
static func _wet_way(fa: Fauna, p: Vector3) -> Vector3:
	for d: float in [0.8, 1.5]:
		for k: int in 12:
			var way := Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0))
			if fa.world.field.is_water(fa._hex_at(p + way * d)):
				return way
	return Vector3.ZERO


static func _drink(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	if fa._scared(a, float(a.life.get("shy", 2.6))) or a.act_t <= 0.0:
		end(a)
		return false
	a.state = Fauna.St.GRAZE
	if a.wet == Vector3.ZERO:
		a.wet = _wet_way(fa, a.pos)
	fa._face(a, a.wet, dt, 3.0)
	a.gait = lerpf(a.gait, 0.0, minf(dt * 5.0, 1.0))
	# Head down for most of it, up now and then to look round.
	var up: bool = fmod(a.act_t + a.phase, 3.4) < 0.8
	a.head_pitch = lerpf(a.head_pitch, -0.05 if up else 1.0 + sin(fa.age * 5.0) * 0.05, minf(dt * 3.0, 1.0))
	return true


# --- Lumi ---------------------------------------------------------------------------------------

static func _watch(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	if a.act_t <= 0.0 or fa._lumi_speed > 1.4 or fa._scared(a, float(a.life.get("watch_m", 3.0)) * 0.75):
		end(a)
		return false
	a.state = Fauna.St.IDLE
	a.gait = lerpf(a.gait, 0.0, minf(dt * 5.0, 1.0))
	fa._face(a, fa._lumi_pos - a.pos, dt, 1.5)
	fa._look_at_lumi(a, dt)
	# A tilt of the head, up and down, as if it smelled him.
	a.head_pitch = lerpf(a.head_pitch, -0.12 + 0.18 * sin(fa.age * 1.7 + a.phase), minf(dt * 3.0, 1.0))
	return true


# --- Companions ---------------------------------------------------------------------------------

static func _friend(fa: Fauna, a: Fauna.Animal) -> Fauna.Animal:
	for o: Fauna.Animal in fa.animals:
		if o != a and o.sp == a.sp and o.act == "" and not (o.state in BUSY) and not o.perch and not o.has_meta("arrive") and o.pos.distance_to(a.pos) < 8.0:
			return o
	return null


static func _play(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	var o: Fauna.Animal = a.mate
	var shy: float = float(a.life.get("shy", 2.6))
	if o == null or o.mate != a or a.act_t <= 0.0 or fa._scared(a, shy) or not (o in fa.animals):
		a.gait = 0.0
		a.bob = 0.0
		end(a)
		return false
	a.state = Fauna.St.WALK
	var run: float = float(a.life.get("run", 2.6))
	if a.act == "chase":
		a.target = o.pos
		if a.pos.distance_to(o.pos) < 0.9 + fa._girth(a):  # caught: now the other one chases
			a.act = "flee_play"
			o.act = "chase"
			a.target = a.pos
	if a.act == "flee_play" and a.pos.distance_to(a.target) < 0.5:
		a.target = fa._wander_target(a, 5.0)
	var was: Vector3 = a.pos
	_run(fa, a, dt, run * (1.12 if a.act == "chase" else 1.0))
	if not fa._dry(a, a.pos, was):  # not through the lake
		a.pos = was
		a.target = was
		a.act_t = 0.0
	return true


## Runs toward a.target the way its kind moves.
static func _run(fa: Fauna, a: Fauna.Animal, dt: float, speed: float) -> void:
	if a.kind in ["hopper", "frog"]:
		a.phase += dt * 10.0
		var air: float = maxf(sin(a.phase), 0.0)
		a.bob = air * 0.13
		a.gait = 0.7 * air
		fa._step(a, speed * (0.4 + air), dt, 0.4)
		return
	fa._step(a, speed, dt, 0.4)
	a.phase += dt * speed * 4.0
	a.gait = lerpf(a.gait, 0.6, minf(dt * 6.0, 1.0))
	a.head_pitch = lerpf(a.head_pitch, -0.05, minf(dt * 4.0, 1.0))


## Keeps to the first of its group; true when it just bolted with the others.
static func _herd(fa: Fauna, a: Fauna.Animal) -> bool:
	var first: Fauna.Animal = a
	for o: Fauna.Animal in fa._close_to(a):
		if o == a or o.sp != a.sp:
			continue
		if o.state == Fauna.St.FLEE and o.t > 2.0:  # one runs, all run, the same way
			end(a)
			a.state = Fauna.St.FLEE
			a.t = o.t
			var to: Vector3 = o.target + (a.pos - o.pos)
			to.y = fa._ground_y(to)
			a.target = to if FaunaRules.spot_ok(fa.world.field, fa._w(to), 0.35) else o.target
			return true
	for o2: Fauna.Animal in fa.animals:
		if o2.sp == a.sp and o2.hex == a.hex and o2.key < first.key:
			first = o2
	if first != a:
		a.home = first.pos
	return false


# --- Robots -------------------------------------------------------------------------------------

## The robots with a body near Lumi, in the animals' own metres, read a few times a second.
static func robots(fa: Fauna) -> PackedVector3Array:
	if fa.age < fa.robots_until:
		return fa.robots_at
	fa.robots_until = fa.age + 0.3
	fa.robots_at = PackedVector3Array()
	var crew: SphereCrew = SphereCrew.active as SphereCrew
	if crew == null or not fa._globe:
		return fa.robots_at
	for u: Dictionary in crew._near_list:
		var p: Vector3 = fa._l((fa.world.field as SphereField).terrain.ground(crew.unit_dir(u)))
		if p.distance_to(fa._lumi_pos) < 45.0:
			fa.robots_at.append(p)
	return fa.robots_at


static func _robot(fa: Fauna, a: Fauna.Animal) -> bool:
	if a.perch or a.kind in ["swim", "school", "swarm", "drift", "surfacer", "soarer"]:
		return false
	var best := Vector3.INF
	var bd: float = ROBOT_LOOK_M
	for p: Vector3 in robots(fa):
		var d: float = p.distance_to(a.pos)
		if d < bd:
			bd = d
			best = p
	a.robot = best
	if best == Vector3.INF:
		return false
	if bd < ROBOT_M + fa._girth(a) and a.act != "aside":
		var away: Vector3 = a.pos - best
		away.y = 0.0
		away = away.normalized() if away.length() > 0.05 else Vector3.FORWARD
		for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
			var to: Vector3 = a.pos + away.rotated(Vector3.UP, turn) * 2.4
			to.y = fa._ground_y(to)
			if _path_ok(fa, a, to):
				_go(a, "aside", to, 5.0)
				return true
	return false


# --- Voice --------------------------------------------------------------------------------------

## A recorded call of its own ("voice" in its data, a sound id), rarely, and never two animals at
## once: one clock for all of them. Silent while the game has no such sound.
static func _voice(fa: Fauna, a: Fauna.Animal) -> void:
	if a.voice == "" or fa.age < fa.voice_next or fa._lumi_dist(a) > VOICE_M:
		return
	if fa._rng.randf() > 0.004:
		return
	if Audio.has_sound(a.voice):
		fa._sound_at(a.voice, a.pos, -8.0)
		fa.voice_next = fa.age + VOICE_GAP_S * fa._rng.randf_range(1.0, 2.5)

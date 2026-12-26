class_name FaunaLife
extends RefCounted
## What an animal does with its day besides standing, walking and eating: it sleeps at night (or by
## day), goes to the water to drink, chases a companion, keeps to its herd and bolts with it, comes a
## little closer when Lumi stands still, and steps out of a robot's way. A species has these through
## "life" in its data (data/fauna.json, data/planets/<id>/fauna.json); without it nothing here runs.
##
##   sleep  "night", "day" or "heat" (noon): when          lie     metres its body sinks lying down (size 1)
##   drink  chance, at each choice, of a drink        play    chance of a chase with one of its own kind
##   watch  chance of coming to look at a still Lumi  watch_m how close it then comes
##   herd   true: keeps near the first of its group and runs when that group runs
##   shy    metres at which a sleeper wakes for Lumi  run     metres a second in a chase
##   nap    chance of lying down for a while in its waking hours
##   roost  true: a bird that sleeps up on a perch, and stays away for the night when none is free
##   perch  "only": a bird that never comes to the ground (it glides from perch to perch)
##   flap   radians a second its wings beat; it glides when it isn't climbing
##   walk, tuck_m   for the habits of a mossback: metres a second, and how near Lumi may come
##   young  {chance, n [min, max], size, model, parent, girth}: young that come with a group and keep to
##          its first animal, in a line behind it on the water. size: beside a grown one's; model: their
##          own mesh (else the same, smaller); parent: the mesh the grown one with them wears
##
## A skinned model with the actions "Rest" and "Sleep" (deer) or "Sleep" (fox) lies down with them;
## any other one sinks by "lie".
##
## One call a frame an animal is updated in (Fauna._update). It either poses the animal itself (true)
## or sets a target and lets the kind's own update walk there (false). `act` on the animal says what
## it is doing: "" (its kind's own life), "to_sleep", "sleep", "to_drink", "drink", "to_watch",
## "watch", "flee_play", "chase", "aside".

const BUSY: Array[int] = [Fauna.St.FLEE, Fauna.St.FLY, Fauna.St.SOAR, Fauna.St.LEAVE, Fauna.St.PET, Fauna.St.FOLLOW]
const NONE: Array[String] = ["school", "swarm", "drift", "surfacer", "soarer"]  # kinds with no such habits
const CHOOSE_S := Vector2(5.0, 11.0)  # seconds between two choices
const LOOK_S: float = 0.4  # seconds between two looks at the herd and the robots
const HEAD_START_S: float = 0.9  # what one that was just caught gets in a game of chase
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
	if a.young and a.kind == "swim":
		return _paddle(fa, a, dt)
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
	if a.young and _keep_up(fa, a, dt):
		return true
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
		"night", "heat":  # heat: OchreLife.dark passes how high the suns stand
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
	if bedtime(l, OchreLife.dark(fa, a), false):
		if bool(l.get("roost", false)) and not a.perch:
			_to_roost(fa, a)
		elif a.perch or a.kind == "swim":
			a.act = "sleep"
		else:
			var warm: Vector3 = Fauna.RIME.bed(fa, a)  # beside something warm, for a species that looks for it
			if warm != Vector3.INF and on_road(fa, warm):
				warm = Vector3.INF
			var bed: Vector3 = warm if warm != Vector3.INF else bed_spot(fa, a, 3.0)
			if bed != Vector3.INF:
				_go(a, "to_sleep", bed, 20.0 if warm == Vector3.INF else 45.0)
		return
	if a.perch or a.kind == "swim":
		return
	var r: float = fa._rng.randf()
	if r < float(l.get("nap", 0.0)) and not fa._scared(a, float(l.get("shy", 2.6)) * 1.6):
		var spot: Vector3 = bed_spot(fa, a, 2.0)
		if spot != Vector3.INF:
			a.nap_until = fa.age + fa._rng.randf_range(25.0, 60.0)
			_go(a, "to_sleep", spot, 20.0)
		return
	if a.young:
		r = fa._rng.randf() * 0.4  # up for a game more often, and nothing else by itself
		_maybe_play(fa, a, r)
		return
	r = fa._rng.randf()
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
	_maybe_play(fa, a, fa._rng.randf())


## Is this the carriageway of a street? Animals cross it, but none lies down there.
static func on_road(fa: Fauna, p: Vector3) -> bool:
	var lay: CityLayout = fa.world.field.layout
	return lay != null and not lay.wild and lay.surface_at(p.x, p.z) == CityLayout.Surface.ROAD


## A place to lie down within r metres, or the nearest one off the street (INF: none, it stays up for now).
static func bed_spot(fa: Fauna, a: Fauna.Animal, r: float) -> Vector3:
	for k: int in 3:
		var p: Vector3 = fa._wander_target(a, r)
		if not on_road(fa, p) and not crowded(fa, a, p, a.yaw if p == a.pos else INF):
			return p
	for ring: int in range(1, 7):
		for k: int in 8:
			var p: Vector3 = a.pos + Vector3.FORWARD.rotated(Vector3.UP, TAU * float(k) / 8.0) * 2.0 * float(ring)
			if not on_road(fa, p) and not crowded(fa, a, p) and FaunaRules.spot_ok(fa.world.field, fa._w(p), 0.35) and fa._dry(a, p, a.pos) \
					and fa.spot_free(p, a.sp, a.kind, a, a.size):
				p.y = fa._ground_y(p)
				return p
	return Vector3.INF


static func _maybe_play(fa: Fauna, a: Fauna.Animal, r: float) -> void:
	if r < float(a.life.get("play", 0.0)):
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
			if FaunaShore.beach(fa, a.pos) or FaunaShore.flooded(fa, a.pos) or on_road(fa, a.pos) or crowded(fa, a, a.pos, a.yaw):
				end(a)  # not with its feet in the water, nor on a street, nor in another sleeper
				return
			a.act = "sleep"
		"to_drink":
			if FaunaShore.toward(fa, a.pos) == Vector3.ZERO:
				end(a)
				return
			a.act = "drink"
			a.act_t = fa._rng.randf_range(4.0, 8.0)
		"to_watch":
			a.act = "watch"
			a.act_t = fa._rng.randf_range(5.0, 11.0)
		_:
			end(a)


# --- Room to lie --------------------------------------------------------------------------------

static var _long: Dictionary = {}  # model -> metres from its middle to its nose or the end of its tail


## How far a stretched out animal reaches from its middle. Its girth keeps standing animals apart, but a
## seal is three times as long as it is broad: two of them slept inside each other, nose to tail.
static func reach(fa: Fauna, a: Fauna.Animal) -> float:
	var model: String = a.wears if a.wears != "" else a.sp
	var id: String = "rig:" + a.rig.id if a.rig else model
	if not _long.has(id):
		var box := AABB()
		if a.rig:
			box = a.rig.body()
		elif FaunaModels.has(model):
			box = FaunaModels.mesh(model).get_aabb()
		_long[id] = maxf(absf(box.position.z), absf(box.end.z))
	return maxf(float(_long[id]) * a.size, fa._girth(a))


## Would it lie in another sleeper at p? yaw: how it lies there. INF: it has yet to walk there and may turn
## any way, and the beds others are on their way to count too. (A seal lies all day long.)
static func crowded(fa: Fauna, a: Fauna.Animal, p: Vector3, yaw: float = INF) -> bool:
	var r: float = fa._girth(a)
	var half: float = reach(fa, a) - r
	var walks: bool = yaw == INF
	if walks:
		r += half
		half = 0.0
		yaw = 0.0
	for o: Fauna.Animal in fa.animals:
		if o == a or o.kind == "swim" or not (o.act in ["sleep", "to_sleep"] or o.kind == "seal") or not fa._grounded(o):
			continue
		var ro: float = fa._girth(o)
		var long: float = reach(fa, o)
		if o.act == "to_sleep":
			if walks and not FaunaSpace.lie_apart(p, yaw, half, r, o.target, 0.0, 0.0, long):
				return true
		elif not FaunaSpace.lie_apart(p, yaw, half, r, o.pos, o.yaw, long - ro, ro):
			return true
	return false


# --- Sleep --------------------------------------------------------------------------------------

static func _sleep(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	var l: Dictionary = a.life
	var shy: float = float(l.get("shy", 2.6))
	var dl: float = fa._lumi_dist(a)
	var woken: bool = dl < shy * 0.6 or (fa._lumi_speed > 3.0 and dl < shy * 1.6)
	if woken and a.perch and a.pos.y - fa._ground_y(a.pos) > 2.2:
		woken = false
	if woken or (not bedtime(l, OchreLife.dark(fa, a), true) and fa.age > a.nap_until):
		end(a)
		a.nap_until = -1.0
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
		a.bob = lerpf(a.bob, (-float(l.get("lie", 0.0) if lying(fa, a) == "" else 0.0) + sin(fa.age * 1.3 + a.phase) * 0.004) * a.size, k)
	return true


## Asleep on land or on its perch, with a plain body (no skeleton to move): nothing but its breath moves.
static func still_asleep(a: Fauna.Animal) -> bool:
	return a.act == "sleep" and a.rig == null and a.kind != "swim" and a.state in [Fauna.St.SLEEP, Fauna.St.TUCK, Fauna.St.PERCH]


## The action a skinned sleeper lies down with ("" none: it is awake, or its model has none). A grown
## deer lies with its head up half of the time.
static func lying(fa: Fauna, a: Fauna.Animal) -> String:
	if a.act != "sleep" or a.rig == null or a.rig.anim == null or not a.rig.anim.has_animation("Sleep"):
		return ""
	if not a.young and a.rig.anim.has_animation("Rest") and fposmod(fa.age * 0.02 + a.phase, 1.0) < 0.5:
		return "Rest"
	return "Sleep"


# --- Perches ------------------------------------------------------------------------------------

const ROOST_M: float = 26.0  # how far a bird goes for a place to sleep


## Must a bird that comes now sit up high?
static func wants_perch(l: Dictionary, night: float) -> bool:
	return str(l.get("perch", "")) == "only" or (bool(l.get("roost", false)) and night > 0.5)


static func _fly_to(a: Fauna.Animal, perch: Vector3, up: float) -> void:
	var way: Vector3 = perch - a.pos
	way.y = 0.0
	a.perch = true
	a.state = Fauna.St.FLY
	a.target = perch
	a.alt = 0.6
	a.vel = way.normalized() * 1.5 + Vector3(0, up, 0)


## Up to a free perch for the night; without one it flies off until morning.
static func _to_roost(fa: Fauna, a: Fauna.Animal) -> void:
	var p: Vector3 = fa._pick_perch(a.pos, ROOST_M)
	if p == Vector3.INF:
		fa._cooldown[a.key] = 60.0
		fa._leave(a)
		return
	_fly_to(a, p, 3.0)


## A perching hunter moves on: silently, to a perch some way off.
static func glide(fa: Fauna, a: Fauna.Animal) -> void:
	var far: Array[Vector3] = []
	for k: int in 6:
		var p: Vector3 = fa._pick_perch(a.pos + Vector3(18, 0, 0).rotated(Vector3.UP, fa._rng.randf() * TAU), 11.0)
		if p != Vector3.INF and absf(p.y - a.pos.y) < 9.0:
			far.append(p)
	if far.is_empty():
		a.t = 10.0
		return
	_fly_to(a, far[fa._rng.randi() % far.size()], 1.6)


# --- Young --------------------------------------------------------------------------------------

## The key of the animal a young one keeps to: "deer|5|y0" -> "deer|5|0"; on the water a line, "|y1" -> "|y0".
static func guide_key(key: String, in_line: bool) -> String:
	var at: int = key.rfind("|") + 1
	var k: int = int(key.substr(at + 1))
	return key.left(at) + ("y%d" % (k - 1) if in_line and k > 0 else "0")


## Sets up the first animal of a group with young, or one of the young (true).
static func born(fa: Fauna, a: Fauna.Animal) -> bool:
	var y: Dictionary = a.life["young"]
	if a.key.ends_with("|0"):
		a.wears = str(y.get("parent", ""))
		a.size = maxf(a.size, float(FaunaRules.def(a.sp).get("scale", 1.0)))
	a.young = a.key.get_slice("|", 2).begins_with("y")
	if a.young:
		a.wears = str(y.get("model", ""))
		a.size *= float(y.get("size", 0.6))
		if y.has("girth"):
			a.girth = float(y["girth"])
		_find_guide(fa, a)
	return a.young


static func _find_guide(fa: Fauna, a: Fauna.Animal) -> void:
	var want: String = guide_key(a.key, a.kind == "swim")
	a.guide = null
	for o: Fauna.Animal in fa.animals:
		if o.key == want and o.state != Fauna.St.LEAVE:
			a.guide = o


## Where a young one is put down: beside its mother, wherever she is by now (INF: she isn't there yet).
static func beside_guide(fa: Fauna, a: Fauna.Animal) -> Vector3:
	var g: Fauna.Animal = a.guide
	if g == null:
		return Vector3.INF
	if a.kind == "swim":
		var p: Vector3 = g.pos + Vector3(sin(g.yaw), 0, cos(g.yaw)) * _line_gap(a)
		return p if fa.open_water(p) and fa.world.field.is_water(fa._hex_at(p)) else g.pos
	return fa.find_spot(a.sp, g.hex, g.pos, 1.6)


## True while its guide is about. A young one left alone for a few seconds goes too.
static func _guided(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	if a.guide != null and a.guide.state != Fauna.St.LEAVE and a.guide in fa.animals:
		a.alone_t = 0.0
		return true
	a.alone_t += dt
	_find_guide(fa, a)
	if a.alone_t > 4.0:
		fa._leave(a)
	return false


## Stays near its mother and runs to her when she has gone on; lies down when she does.
static func _keep_up(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	if not _guided(fa, a, dt):
		return false
	var g: Fauna.Animal = a.guide
	var gap: float = fa._girth(a) + fa._girth(g) + 0.3
	var way: Vector3 = a.pos - g.pos
	way.y = 0.0
	var d: float = way.length()
	a.home = g.pos
	if g.act == "sleep" and a.act == "" and d < gap * 2.5 and fa.age >= a.try_at and not on_road(fa, a.pos):
		if not crowded(fa, a, a.pos, a.yaw):
			a.act = "sleep"
			a.nap_until = g.nap_until
			return true
		a.try_at = fa.age + LOOK_S  # no room just here: it does not ask again in every frame
	if not (a.act in ["", "follow"]) or d < (gap + 0.55 if a.act == "follow" else maxf(gap * 2.6, gap + 1.0)):
		if a.act == "follow":
			end(a)
			a.state = Fauna.St.IDLE
			a.bob = 0.0
		return false
	if a.look_t <= 0.0 or a.act == "":
		if a.act == "" and fa.age < a.try_at:
			return false  # there was no way to her a moment ago
		a.look_t = LOOK_S
		a.try_at = fa.age + LOOK_S
		var to: Vector3 = g.pos + way / d * gap
		to.y = fa._ground_y(to)
		if not fa._line_clear(a.pos, to) or not _path_ok(fa, a, to):
			if a.act == "follow":
				end(a)
				a.state = Fauna.St.IDLE
				a.bob = 0.0
			return false
		a.target = to
		a.act = "follow"
	a.state = Fauna.St.WALK
	_run(fa, a, dt, clampf(d * 0.7, 0.75, float(a.life.get("run", 3.0)) * 1.3))
	return true


static func _line_gap(a: Fauna.Animal) -> float:
	return (0.34 if a.key.ends_with("|y0") else 0.19) * a.size


## Ducklings: one behind the other in their mother's wake, bunching a little when she stops.
static func _paddle(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	a.phase += dt * 5.0
	a.bob = sin(a.phase) * 0.004
	a.pos.y = fa._water_y(a.pos) - 0.004
	if not _guided(fa, a, dt):
		return true
	var g: Fauna.Animal = a.guide
	var asleep: bool = g.act == "sleep"
	a.act = "sleep" if asleep else ""
	a.state = Fauna.St.SWIM
	var side: float = sin(fa.age * 0.7 + a.phase * 0.02 + float(hash(a.key) % 7)) * 0.07
	var to: Vector3 = g.pos + Basis(Vector3.UP, g.yaw) * Vector3(side, 0, _line_gap(a)) - a.pos
	to.y = 0.0
	var d: float = to.length()
	if d > 0.05:
		var np: Vector3 = a.pos + to / d * minf(minf(d * 1.8, 1.9) * dt, d)
		if fa.world.field.is_water(fa._hex_at(np)) and fa.open_water(np):
			a.pos = np
		fa._face(a, to if d > 0.12 else g.pos - a.pos, dt, 4.0)
	a.head_yaw = lerpf(a.head_yaw, 1.75 if asleep else 0.35 * sin(fa.age * 0.9 + a.phase * 0.05), minf(dt * 2.0, 1.0))
	a.head_pitch = lerpf(a.head_pitch, 0.25 if asleep else 0.0, minf(dt * 2.0, 1.0))
	return true


# --- Water --------------------------------------------------------------------------------------

## A free place on dry clean ground at the water's edge within WATER_M, or Vector3.INF.
static func water_spot(fa: Fauna, a: Fauna.Animal) -> Vector3:
	var turn: float = fa._rng.randf() * TAU
	for k: int in 12:
		var way := Vector3(cos(turn + TAU * k / 12.0), 0, sin(turn + TAU * k / 12.0))
		var p: Vector3 = FaunaShore.edge(fa, a.pos, way, WATER_M)
		if p == Vector3.INF:
			continue
		p -= way * FaunaSpace.radius_of(a.sp, a.kind) * a.size * 0.6
		p.y = fa._land_y(p) + FaunaShore.bank(fa, p, FaunaShore.wet(fa, p))
		if _path_ok(fa, a, p):
			return p
	return Vector3.INF


static func _path_ok(fa: Fauna, a: Fauna.Animal, to: Vector3) -> bool:
	var f: HexField = fa.world.field
	if (not FaunaRules.spot_ok(f, fa._w(to), 0.3) and not FaunaShore.beach(fa, to)) or fa._in_water(to) or not fa.spot_free(to, a.sp, a.kind, a, a.size):
		return false
	var n: int = maxi(1, int(a.pos.distance_to(to) / 1.2))
	for i: int in range(1, n + 1):
		var p: Vector3 = a.pos.lerp(to, float(i) / n)
		if (not FaunaRules.spot_ok(f, fa._w(p), 0.25) and not FaunaShore.beach(fa, p)) or fa._in_water(p) or fa._props_blocked(p, FaunaSpace.radius_of(a.sp, a.kind) * a.size * 0.7):
			return false
	return true


static func _drink(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	if fa._scared(a, float(a.life.get("shy", 2.6))) or a.act_t <= 0.0:
		end(a)
		a.target = fa._wander_target(a, 4.0)  # back up the bank
		a.state = Fauna.St.WALK
		return false
	a.state = Fauna.St.GRAZE
	if a.wet == Vector3.ZERO:
		a.wet = FaunaShore.toward(fa, a.pos)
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
	if a.act == "chase" and fa.age < a.try_at:  # it lets the other one get away first
		a.gait = lerpf(a.gait, 0.0, minf(dt * 8.0, 1.0))
		a.bob = lerpf(a.bob, 0.0, minf(dt * 10.0, 1.0))
		fa._face(a, o.pos - a.pos, dt)
		return true
	if a.act == "chase":
		a.target = o.pos
		if a.pos.distance_to(o.pos) < 0.9 + fa._girth(a):  # caught: now the other one chases
			a.act = "flee_play"
			o.act = "chase"
			a.target = a.pos
			o.try_at = fa.age + HEAD_START_S  # or it is caught again in the same step, over and over
	if a.act == "flee_play" and a.pos.distance_to(a.target) < 0.5:
		a.target = fa._wander_target(a, 5.0)
		if a.target == a.pos:  # nowhere to run: the game is over
			a.act_t = 0.0
	var was: Vector3 = a.pos
	_run(fa, a, dt, run * (1.12 if a.act == "chase" else 1.0))
	if a.act == "chase" and a.target == a.pos:  # a wall or a post between them: the game is over
		a.act_t = 0.0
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
			a.target = to if FaunaRules.spot_ok(fa.world.field, fa._w(to), 0.35) and fa._line_clear(a.pos, to) else fa._flee_target(a, maxf(o.pos.distance_to(o.target), 2.0))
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

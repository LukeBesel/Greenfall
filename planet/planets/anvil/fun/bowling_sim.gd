extends RefCounted
## What rolls, slides and falls over on Lumi's lanes (bowling_lane.gd): a small simulation in the
## lane's own plane, x across and y along it (Vector2). A drum is a disc until it is hit hard enough;
## then it tips over and is as long as it is tall, so that it takes its neighbours along. Rigid
## bodies would need gravity turned to the planet's centre and settle differently on every machine;
## this gives the same roll for the same push, and always comes to rest.

const STEP: float = 1.0 / 120.0
const REST_MS: float = 0.05
const TIP_BACK_S: float = 1.1

class Body:
	extends RefCounted
	var kind: String = "drum"  # "drum", "ball", "puck"
	var index: int = 0
	var pos := Vector2.ZERO  # a drum's foot
	var vel := Vector2.ZERO
	var r: float = 0.27
	var mass: float = 1.0
	var tall: float = 0.0
	var tip: float = 0.0     # 0 upright .. 1 lying
	var tip_v: float = 0.0
	var tipping: bool = false
	var rock: float = 0.0    # seconds left of a wobble that will not tip it
	var rock_amp: float = 0.0
	var way := Vector2(0, 1)  # where its head falls
	var spin: float = 0.0    # turning of a lying drum, rad/s
	var roll: float = 0.0    # metres rolled sideways, for the look
	var gutter: float = 0.0  # which gutter it fell in: -1, 0, 1
	var out: bool = false
	var moved: bool = false

	func lean() -> float:
		return tip * tip * PI * 0.5

	func reach() -> float:
		return tall * sin(lean())

	func middle() -> Vector2:
		return pos + way * reach() * 0.5

	func down() -> bool:
		return tipping or tip > 0.0 or out


var cfg: Dictionary
var bodies: Array[Body] = []
var time: float = 0.0
var over: bool = true
## Lumi on the lane: {at, vel, r}. Nothing moves him; whatever touches him sets `touched`.
var guest: Dictionary = {}
var touched: bool = false
## What was heard since the last step: [[kind, strength, at]].
var knocks: Array = []


func _init(p_cfg: Dictionary) -> void:
	cfg = p_cfg


func add(kind: String, at: Vector2, index: int = 0) -> Body:
	var b := Body.new()
	var c: Dictionary = cfg[kind]
	b.kind = kind
	b.index = index
	b.pos = at
	b.r = float(c["r"])
	b.mass = float(c["mass"])
	b.tall = float(c.get("tall", 0.0)) if kind == "drum" else 0.0
	bodies.append(b)
	return b


func start() -> void:
	time = 0.0
	over = false
	touched = false


func of_kind(kind: String) -> Array[Body]:
	return bodies.filter(func(b: Body) -> bool: return b.kind == kind)


func advance(delta: float) -> void:
	var left: float = minf(delta, 0.1)
	while left > 0.0 and not over:
		_step(minf(STEP, left))
		left -= STEP


## Runs to the end at once (tests, the dev walk).
func finish() -> void:
	while not over:
		_step(STEP)


func _step(dt: float) -> void:
	time += dt
	var busy: bool = false
	for b: Body in bodies:
		if b.out:
			continue
		_move(b, dt)
		busy = busy or b.vel.length() > REST_MS or b.tipping or b.rock > 0.0
	for i: int in bodies.size():
		var a: Body = bodies[i]
		if a.out or a.gutter != 0.0:
			continue
		for k: int in range(i + 1, bodies.size()):
			var b: Body = bodies[k]
			if not b.out and b.gutter == 0.0:
				_meet(a, b)
		if not guest.is_empty():
			_meet_guest(a)
	over = not busy or time >= float(cfg["longest_s"])
	if over:
		for b: Body in bodies:
			b.vel = Vector2.ZERO
			b.spin = 0.0
			b.rock = 0.0
			if b.tipping:
				b.tipping = false
				b.tip = 1.0


func _move(b: Body, dt: float) -> void:
	var c: Dictionary = cfg[b.kind]
	var drag: float = float(c["drag"])
	if b.kind == "drum" and b.down():
		# On its side a drum rolls across its length and scrapes along it.
		var across: Vector2 = b.vel - b.way * b.vel.dot(b.way)
		b.roll += across.dot(Vector2(b.way.y, -b.way.x)) * dt
		drag = lerpf(float(c["drag_roll"]), drag, absf(b.vel.normalized().dot(b.way)))
		b.spin = move_toward(b.spin, 0.0, 5.0 * dt)
		var mid: Vector2 = b.middle()
		b.way = b.way.rotated(b.spin * dt)
		b.pos = mid - b.way * b.reach() * 0.5
	if b.gutter != 0.0:
		b.vel.x = 0.0
		b.pos.x = move_toward(b.pos.x, b.gutter * float(cfg["gutter_x"]), 1.6 * dt)
		drag *= 0.6
	b.vel = b.vel.move_toward(Vector2.ZERO, drag * dt)
	b.pos += b.vel * dt
	if b.tipping:
		b.tip_v += 5.0 * dt
		var mid: Vector2 = b.middle()
		b.tip = minf(1.0, b.tip + b.tip_v * dt)
		b.pos = mid - b.way * b.reach() * 0.5  # it falls about its middle, its foot kicks back
		if b.tip >= 1.0:
			b.tipping = false
			knocks.append(["fall", 1.0, b.pos])
	b.rock = maxf(0.0, b.rock - dt)
	_walls(b)


func _walls(b: Body) -> void:
	var wide: float = float(cfg["half"])
	var end: float = float(cfg["end"])
	if b.kind != "drum":
		if b.gutter == 0.0 and absf(b.pos.x) > wide:
			b.gutter = signf(b.pos.x)
			knocks.append(["gutter", b.vel.length(), b.pos])
		if b.pos.y > end - b.r:
			b.pos.y = end - b.r
			if b.vel.y > 0.0:
				knocks.append(["stop", b.vel.y, b.pos])
				b.vel = Vector2(0.0, -b.vel.y * 0.12)
				b.out = b.kind == "puck"
		if b.kind == "puck" and b.gutter != 0.0 and b.vel.length() < 0.4:
			b.out = true
		return
	var side: float = float(cfg["side"])
	for far: float in ([0.0, b.reach()] if b.down() else [0.0]):
		var at: Vector2 = b.pos + b.way * far
		var push := Vector2(clampf(at.x, -side + b.r, side - b.r) - at.x, minf(at.y, end - b.r) - at.y)
		if push != Vector2.ZERO:
			b.pos += push
			var n: Vector2 = push.normalized()
			var into: float = b.vel.dot(n)
			if into < 0.0:
				b.vel -= n * into * 1.25
				b.spin *= 0.6
				if into < -0.8:
					knocks.append(["drum", -into, at])


## The parts of a body that can touch: its foot, and its head while it tips and lies.
static func _ends(b: Body) -> Array[Vector2]:
	if b.tall > 0.0 and b.down():
		var far: float = b.reach()
		return [b.pos, b.pos + b.way * far * 0.5, b.pos + b.way * far]
	return [b.pos]


func _meet(a: Body, b: Body) -> void:
	var near: float = a.r + b.r
	if a.middle().distance_squared_to(b.middle()) > (near + (a.tall + b.tall) * 0.5) ** 2:
		return
	var best: float = 0.0
	var pa := Vector2.ZERO
	var pb := Vector2.ZERO
	for u: Vector2 in _ends(a):
		for v: Vector2 in _ends(b):
			var deep: float = near - u.distance_to(v)
			if deep > best:
				best = deep
				pa = u
				pb = v
	if best <= 0.0:
		return
	var n: Vector2 = (pb - pa).normalized() if pa.distance_to(pb) > 0.001 else Vector2(0, 1)
	var share: float = b.mass / (a.mass + b.mass)
	a.pos -= n * best * share
	b.pos += n * best * (1.0 - share)
	var at: Vector2 = pa + n * a.r
	var hit: float = _bounce(a, b, at, n)
	if hit > 0.0:
		a.moved = true
		b.moved = true
		if hit > 0.25:
			knocks.append([_sound(a, b), hit, at])


static func _sound(a: Body, b: Body) -> String:
	if a.kind == "puck":
		return "puck"
	return "drum" if a.kind == b.kind else "hit"


## Pushes two bodies apart at a point and returns how fast they met.
func _bounce(a: Body, b: Body, at: Vector2, n: Vector2) -> float:
	var ra: Vector2 = at - a.middle()
	var rb: Vector2 = at - b.middle()
	var va: Vector2 = a.vel + Vector2(-ra.y, ra.x) * a.spin
	var vb: Vector2 = b.vel + Vector2(-rb.y, rb.x) * b.spin
	var close: float = (va - vb).dot(n)
	if close <= 0.0:
		return 0.0
	var ia: float = _turns(a)
	var ib: float = _turns(b)
	var give: float = 1.0 / a.mass + 1.0 / b.mass + ra.cross(n) ** 2 * ia + rb.cross(n) ** 2 * ib
	var push: float = (1.0 + float(cfg["bounce"])) * close / give
	a.vel -= n * push / a.mass
	b.vel += n * push / b.mass
	a.spin -= ra.cross(n) * push * ia
	b.spin += rb.cross(n) * push * ib
	_struck(a, -n * push / a.mass)
	_struck(b, n * push / b.mass)
	return close


## 1 / (its resistance to turning): only a lying drum is turned by a hit on its end.
static func _turns(b: Body) -> float:
	if b.kind != "drum" or not b.down():
		return 0.0
	return 1.0 / (b.mass * (b.tall * b.tall / 12.0 + b.r * b.r * 0.5))


## A drum hit hard enough goes over the way it was hit; a light touch only rocks it.
func _struck(b: Body, change: Vector2) -> void:
	if b.kind != "drum" or b.down():
		return
	var hard: float = change.length()
	if hard >= float(cfg["drum"]["tip_ms"]):
		b.tipping = true
		b.tip_v = 0.7 + hard * 0.35
		b.way = change.normalized()
	elif hard > 0.08 and b.rock <= 0.2:
		b.rock = TIP_BACK_S
		b.rock_amp = hard / float(cfg["drum"]["tip_ms"])
		b.way = change.normalized()


## Lumi in the way: he does not give, and what he touches does not count.
func _meet_guest(b: Body) -> void:
	var him: Vector2 = guest["at"]
	for at: Vector2 in _ends(b):
		var gap: Vector2 = at - him
		var deep: float = b.r + float(guest["r"]) - gap.length()
		if deep <= 0.0:
			continue
		var n: Vector2 = gap.normalized() if gap.length() > 0.001 else Vector2(0, 1)
		b.pos += n * deep
		touched = true
		var close: float = ((guest["vel"] as Vector2) - b.vel).dot(n)
		if close > 0.0:
			b.vel += n * close * 1.2
			_struck(b, n * close * 1.2)
			b.moved = true
			if close > 0.5:
				knocks.append(["guest", close, at])
		return


# --- Setting up and counting ---------------------------------------------------------------------

## Where ten drums stand: a triangle, its point toward Lumi.
static func triangle(first: float, gap: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for row: int in 4:
		for k: int in row + 1:
			out.append(Vector2((k - row * 0.5) * gap, first + row * gap * 0.866))
	return out


func fallen() -> int:
	return of_kind("drum").filter(func(b: Body) -> bool: return b.down()).size()


## Points of a puck at rest by the ring its middle lies in: rings [[radius, points], ..], small first.
static func ring_points(at: Vector2, middle: Vector2, rings: Array) -> int:
	for ring: Array in rings:
		if at.distance_to(middle) <= float(ring[0]):
			return int(ring[1])
	return 0

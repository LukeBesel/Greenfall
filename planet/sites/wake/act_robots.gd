extends WakeAct
## The crew notices. Robots near the landmark stop, turn to it and answer one after another, each
## after its nature: a hop, a nod, a turn on the spot, a blink of its lamp. One looks the wrong way,
## then hurries. Lumi gives a small hop when the player lets him stand. With no robot near it is over
## at once.
## Only their bodies are held. The crew goes on thinking for them (mode, job, path, hopper and what
## is saved are never touched) and a body carries on from where it stopped.
## opts: "near" metres (60), "most" robots (10), "gap" seconds between two answers, "miss" false: none
##       looks the wrong way, "lumi" false: he stays put

const STOP_S: float = 0.4
const LOOK_AT_S: float = 0.5
const FIRST_S: float = 1.7
const BACK_S: float = 0.55
const TURN_RATE: float = 2.6
const HURRY_RATE: float = 6.5
const ANSWER_S: Dictionary = {"hop": 0.95, "nod": 0.9, "spin": 1.1, "blink": 1.3}
## By type; two of a type may differ (by name).
const NATURE: Dictionary = {
	"scoopie": ["hop", "spin", "hop"], "haulbug": ["nod"], "finder": ["blink", "spin"], "seedling": ["hop", "nod"],
	"drip": ["nod", "blink"], "multibot": ["spin", "hop"], "skimmer": ["blink", "nod"], "dredger": ["nod", "blink"],
	"frost_plow": ["nod", "hop"], "sand_sifter": ["spin", "blink"], "scrap_cutter": ["blink", "nod"],
}

## One robot held for the moment.
class Held:
	var unit: Dictionary
	var bot: SphereBot
	var life: Node
	var badge: Node3D
	var how: String
	var starts: float          # when it notices
	var answers: float         # when it answers
	var from: Vector3          # the heading it had
	var wrong: bool = false
	var stall: float = 0.0
	var waypoint: float = 0.0
	var piece: float = 0.0
	var beeped: bool = false
	var landed: int = 0
	var leaves: float = 0.0    # when it turns back

var _held: Array[Held] = []
var _over: bool = false
var _hopped: bool = false


func begin() -> void:
	var crews: Variant = purpose.so.get("crews")
	var crew: SphereCrew = crews.crew if crews else null
	if crew != null:
		_gather(crew)
	_over = _held.is_empty()


func done() -> bool:
	return _over


func step(dt: float) -> void:
	if _over:
		return
	if not _hopped and t >= 1.1:
		_hopped = true
		if bool(opt("lumi", true)):
			_lumi_hops()
	for h: Held in _held.duplicate():
		if t < h.starts:
			continue
		if not is_instance_valid(h.bot) or not is_same(h.unit["bot"], h.bot):  # it went out of sight
			_held.erase(h)
		elif t >= h.leaves + BACK_S:
			_let_go(h)
			_held.erase(h)
		else:
			_act(h, dt)
	_over = _held.is_empty() or t > 20.0


func _exit_tree() -> void:
	for h: Held in _held:
		if t >= h.starts:
			_let_go(h)
	_held.clear()


func _gather(crew: SphereCrew) -> void:
	var near: float = float(opt("near", 60.0))
	var from: Array[Dictionary] = []
	for u: Dictionary in crew.near_units():
		var b: SphereBot = u["bot"]
		if b == null or is_same(u, crew.rescue) or str(u["mode"]) in ["hello", "passenger"] or not b.visual is RobotVisual:
			continue
		if b.crossing != null and (b.crossing.on_deck(b.dir) or b.crossing.ramps.has(b.goal)):
			continue  # nobody stops on the bridge
		if b.global_position.distance_to(foot) <= near:
			from.append(u)
	from.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return (x["bot"] as Node3D).global_position.distance_squared_to(foot) < (y["bot"] as Node3D).global_position.distance_squared_to(foot))
	from.resize(mini(from.size(), int(opt("most", 10))))
	var gap: float = float(opt("gap", clampf(3.6 / maxf(1.0, from.size()), 0.34, 0.75)))
	var misses: int = from.size() / 2 if from.size() > 1 and bool(opt("miss", true)) else -1
	var turn: int = 0
	for i: int in from.size():
		var h := Held.new()
		h.unit = from[i]
		h.bot = h.unit["bot"]
		h.life = h.bot.get_node_or_null("Life")
		h.badge = h.bot.get_node_or_null("Badge") as Node3D
		var ways: Array = NATURE.get(str(h.unit["type"]), ["nod", "blink"])
		h.how = ways[absi(hash(str(h.unit["name"]))) % ways.size()]
		if Settings.reduced_motion and h.how != "blink":
			h.how = "nod"
		h.wrong = i == misses
		h.starts = 0.12 * i
		h.answers = FIRST_S + gap * (from.size() - 1 if h.wrong else turn) + (0.75 if h.wrong else 0.0)
		if not h.wrong:
			turn += 1
		h.leaves = h.answers + float(ANSWER_S[h.how]) + 0.35
		_held.append(h)


func _hold(h: Held) -> void:
	h.from = h.bot.heading
	h.stall = float(h.unit.get("stall_t", 0.0))
	h.waypoint = float(h.unit.get("wp_t", 0.0))
	h.piece = float(h.unit.get("piece_t", 0.0))
	h.bot.set_process(false)
	if h.life:
		h.life.set_process(false)


func _act(h: Held, dt: float) -> void:
	var b: SphereBot = h.bot
	if h.from == Vector3.ZERO:
		_hold(h)
	# Its clocks for "I am getting nowhere" stand still with it, or it would give its job up.
	h.unit["stall_t"] = h.stall
	if h.unit.has("wp_t"):
		h.unit["wp_t"] = minf(float(h.unit["wp_t"]), h.waypoint)
	if h.unit.has("piece_t"):
		h.unit["piece_t"] = minf(float(h.unit["piece_t"]), h.piece)
	var s: float = t - h.starts
	b.moving_speed = lerpf(b.moving_speed, 0.0, SphereMath.damp(7.0, dt)) if s < STOP_S * 2.0 else 0.0
	if b.moving_speed > 0.02:  # it rolls out, as it does at any stop
		b.dir = SphereMath.advance(b.dir, b.heading, b.moving_speed * dt / b.surface.radius)[0]
		b.heading = SphereMath.tangent_dir(b.heading, b.dir)
		b._keep_out()
	var rv: RobotVisual = b.visual as RobotVisual
	var u: float = clampf((t - h.answers) / float(ANSWER_S[h.how]), 0.0, 1.0)
	var spin: float = 0.0
	var lift: float = 0.0
	if t >= h.answers:
		if not h.beeped:
			h.beeped = true
			var pitch: float = 0.85 + 0.09 * (absi(hash(h.unit["name"])) % 7)
			sound("wake_robot_chirp", b.global_position, pitch, -8.0) or sound("beep", b.global_position, pitch, -14.0)
			if h.how == "nod":
				rv.nod(1.2)
		match h.how:
			"hop":
				lift = _hops(h, rv, u)
			"spin":
				spin = TAU * smoothstep(0.0, 1.0, u)
			"nod":
				if u > 0.5 and h.landed == 0:
					h.landed = 1
					rv.nod(0.8)
	_turn(h, s, dt)
	b._apply_transform(dt)
	if spin != 0.0 and u < 1.0:
		b.global_basis = b.global_basis.rotated(b.global_basis.y.normalized(), spin)
	b.global_position += b.dir * lift
	rv.attend = Vector3.ZERO if (h.wrong and t < h.answers - 0.7) or t > h.leaves else top
	rv.mood = RobotVisual.MOOD_READY
	rv.salute = sin(u * PI) if h.how in ["hop", "nod"] and not Settings.reduced_motion else 0.0
	rv.animate(b.moving_speed, false, dt)
	if h.how == "blink" and h.badge:
		var dark: bool = (u > 0.05 and u < 0.35) or (u > 0.6 and u < 0.9)  # two slow ones
		h.badge.visible = Settings.calm_light() or not dark
		if dark and rv._eye:
			rv._eye.scale.y = lerpf(rv._eye.scale.y, 0.1, SphereMath.damp(16.0, dt))


## Two hops, the second smaller, each caught by its springs.
func _hops(h: Held, rv: RobotVisual, u: float) -> float:
	var first: float = clampf(u / 0.55, 0.0, 1.0)
	var second: float = clampf((u - 0.62) / 0.38, 0.0, 1.0)
	if (first >= 1.0 and h.landed == 0) or (second >= 1.0 and h.landed == 1):
		h.landed += 1
		rv.nod(0.5)
		sound("thunk", h.bot.global_position, 1.3, -20.0)
	return 0.42 * 4.0 * first * (1.0 - first) + 0.18 * 4.0 * second * (1.0 - second)


## Toward the landmark, or for the one that missed it first the other way; at the end back to where
## it was heading.
func _turn(h: Held, s: float, dt: float) -> void:
	var b: SphereBot = h.bot
	if s < LOOK_AT_S * 0.6:
		return
	var mast: Vector3 = SphereMath.tangent_dir(top - b.global_position, b.dir, b.heading)
	var want: Vector3 = mast
	var rate: float = TURN_RATE
	if t > h.leaves:
		want = SphereMath.tangent_dir(h.from, b.dir, b.heading)
		rate = HURRY_RATE
	elif h.wrong:
		if t < h.answers - 0.7:
			want = SphereMath.tangent_dir(mast.rotated(b.dir, 2.5), b.dir, b.heading)
		else:
			rate = HURRY_RATE
	var left: float = b.heading.angle_to(want)
	b.heading = SphereSteer.turn(b.dir, b.heading, want, minf(rate, 0.4 + left * 5.0), dt)


func _let_go(h: Held) -> void:
	var b: SphereBot = h.bot
	if not is_instance_valid(b) or h.from == Vector3.ZERO:
		return
	b.heading = SphereMath.tangent_dir(h.from, b.dir, b.heading)
	b._desired_s = b.heading
	b._apply_transform(0.0)
	b.set_process(true)
	if is_instance_valid(h.badge):
		h.badge.visible = true
	if is_instance_valid(h.life):
		h.life.set_process(true)
	if is_instance_valid(b.visual):
		(b.visual as RobotVisual).salute = 0.0
		(b.visual as RobotVisual).attend = Vector3.ZERO


## The game's own hop, the small one of a short press. Not while he is moved, carries, or may not.
func _lumi_hops() -> void:
	var p: Patch = lumi as Patch
	if p == null or Settings.reduced_motion or p.sphere_motor == null or not p.can_hop() or p.input.get("enabled") == false:
		return
	var m: SphereMotor = p.sphere_motor
	if not m.grounded or m.hv.length() > 0.3 or not p.carried.is_empty() \
			or Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.2:
		return
	m._buffer = 0.1

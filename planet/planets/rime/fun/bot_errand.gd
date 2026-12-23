extends RefCounted
## Sends one idle robot of the crew a little way to something, where it stands before it and pats it a few
## times, then lets it go. It uses the crew's own "hello" (SphereCrew.greet): in that mode a robot drives to
## one point, lifts its tool, nods, and then looks for work again. The mode ends by itself 3.4 s after its
## clock is no longer held here, and the crew does not save it, so a robot is never left standing whatever
## happens to the piece that sent it. No job, claim, bale or load is touched: only a robot without any goes.

const UP_T: float = 2.5    # on the hello's clock: tool up, no turning
const DOWN_T: float = 1.6  # tool down
const BEAT_S: float = 0.62

var crew: SphereCrew
var unit: Dictionary = {}
var to: Node3D             # what it goes to
var on_pat: Callable       # once a pat
var pats: int = 0
var there: bool = false

var _t: float = 0.0
var _limit: float = 9.0
var _near: float = 3.2


## A robot with nothing at all to do.
static func is_free(c: SphereCrew, u: Dictionary) -> bool:
	return u["bot"] != null and u["mode"] == "idle" and str(u["idle"]) != "" and int(u["job"]) < 0 and int(u["bale"]) < 0 \
			and float(u["hopper"]) <= 0.0 and (u["carry"] as Array).is_empty() and not is_same(u, c.rescue)


## Nothing solid stands on the straight way there.
static func can_reach(c: SphereCrew, u: Dictionary, at: Vector3) -> bool:
	var b: SphereBot = u["bot"]
	return c._clear_of_walls(b.dir, at.normalized(), b.global_position.distance_to(at), null, b.body_radius)


func send(c: SphereCrew, u: Dictionary, at: Vector3, p_to: Node3D, p_on_pat: Callable, limit_s: float = 9.0) -> void:
	crew = c
	unit = u
	to = p_to
	on_pat = p_on_pat
	_limit = limit_s
	_near = at.distance_to(p_to.global_position) + 1.6
	u["mode"] = "hello"
	u["work_t"] = 0.0
	(u["bot"] as SphereBot).go_to_point(at)


## False when it is over.
func tick(delta: float) -> bool:
	if unit.is_empty():
		return false
	if not is_instance_valid(crew) or unit["bot"] == null or unit["mode"] != "hello" or not is_instance_valid(to):
		unit = {}
		return false
	var bot: SphereBot = unit["bot"]
	_t += delta
	if not there:
		unit["work_t"] = 0.0
		if not bot.has_goal() and bot.global_position.distance_to(to.global_position) <= _near:
			there = true
			_t = 0.0
		elif _t > _limit or not bot.has_goal():
			let_go()
			return false
		return true
	# It turns to it first, then pats.
	var want: Vector3 = SphereMath.tangent_dir(to.global_position - bot.global_position, bot.dir, bot.heading)
	bot.heading = SphereSteer.turn(bot.dir, bot.heading, want, minf(bot.turn_rate, 2.0), delta)
	bot._desired_s = bot.heading
	if _t < 0.9:
		unit["work_t"] = DOWN_T
		return true
	var beat: float = (_t - 0.9) / BEAT_S
	unit["work_t"] = UP_T if fmod(beat, 1.0) < 0.55 else DOWN_T
	if int(beat + 0.3) > pats:
		pats += 1
		var rv: RobotVisual = bot.visual as RobotVisual
		if rv != null and rv._arm == null:
			rv.nod(0.5)  # no tool to lift: it nods at it
		if on_pat.is_valid():
			on_pat.call()
	if beat > 3.2:
		let_go()
		return false
	return true


## Back to its own business.
func let_go() -> void:
	if not unit.is_empty() and unit["mode"] == "hello":
		unit["work_t"] = SphereCrew.HELLO_S
	unit = {}

class_name BotLife
extends Node
## How a robot of the crew carries itself beyond driving and working. It notices Lumi and looks
## at her, nods when she stops close by and when it finishes a hex, settles down to rest after a
## while with nothing to do and wakes when Lumi comes by, and looks about when it waits for
## something only the player can give it. Each robot has its own temper, fixed by its name, so a
## crew does not move as one: how far off it notices Lumi, how long it keeps looking, how soon
## it rests and how quick its head is.
##
## It only feeds RobotVisual (attend, mood, pace, nod()); the crew's logic never reads it. Lives
## on near robots, as a child of the SphereBot beside the Badge.

## Lumi's head above her feet (m): what a robot looks at.
const LOOK_UP_M: float = 0.55
## Lumi this close and nearly still: a nod hello, at most once per HELLO_GAP_S.
const HELLO_M: float = 3.0
const HELLO_GAP_S: float = 45.0
## Lumi this close wakes a resting robot.
const WAKE_M: float = 4.5

var crew: SphereCrew
var unit: Dictionary = {}
## Temper, each 0..1, from the robot's name.
var curious: float = 0.5
var calm: float = 0.5
var brisk: float = 0.5

var _notice_m: float = 8.0
var _rest_after_s: float = 30.0
var _idle_s: float = 0.0
var _look_t: float = 0.0      # > 0: looking at Lumi; < 0: looking away for a while
var _was_near: bool = false
var _hello_t: float = 0.0
var _cells: float = -1.0
var _focus_prev := Vector3.ZERO
var _focus_speed: float = 0.0


func setup(p_crew: SphereCrew, p_unit: Dictionary) -> void:
	crew = p_crew
	unit = p_unit
	set_temper(str(p_unit.get("name", "")))


## Three steady numbers from the name: the same robot is the same character in every session.
func set_temper(robot_name: String) -> void:
	var h: int = absi(hash("life:" + robot_name))
	curious = float(h % 101) / 100.0
	calm = float((h / 101) % 101) / 100.0
	brisk = float((h / 10201) % 101) / 100.0
	_notice_m = lerpf(5.5, 10.0, curious)
	_rest_after_s = lerpf(45.0, 18.0, calm)


func _process(delta: float) -> void:
	var bot: SphereBot = get_parent() as SphereBot
	if bot == null or crew == null or unit.is_empty():
		return
	var rv: RobotVisual = bot.visual as RobotVisual
	if rv == null:
		return
	var lumi := Vector3.ZERO
	if crew.focus != null and is_instance_valid(crew.focus):
		var up: Vector3 = crew.focus.global_basis.y.normalized()
		lumi = crew.focus.global_position + up * LOOK_UP_M
		if _focus_prev != Vector3.ZERO and delta > 0.0:
			_focus_speed = lerpf(_focus_speed, _focus_prev.distance_to(lumi) / delta, clampf(delta * 6.0, 0.0, 1.0))
		_focus_prev = lumi
	tick(rv, delta, CrewTalk.state(crew, unit), bot.moving_speed, bot.global_position, lumi, _focus_speed,
		float((unit.get("log", {}) as Dictionary).get("cells", 0.0)))


## One step, apart from the scene so a test can drive it. `state` is CrewTalk's; `lumi` is ZERO
## when there is nobody to look at.
func tick(rv: RobotVisual, delta: float, state: int, speed: float, at: Vector3, lumi: Vector3, lumi_speed: float, cells: float) -> void:
	rv.pace = lerpf(0.85, 1.2, brisk)
	var parked: bool = speed < 0.15 and (state == CrewTalk.IDLE or state == CrewTalk.HELP)
	var dist: float = at.distance_to(lumi) if lumi != Vector3.ZERO else INF
	var near: bool = dist < _notice_m
	# A hex finished: one nod, whoever is watching.
	if _cells >= 0.0 and cells > _cells:
		rv.nod(0.8)
	_cells = cells
	# Rest comes with time and goes with a job or with company.
	# It does not nod off with Lumi standing by it.
	if not (parked and state == CrewTalk.IDLE):
		_idle_s = 0.0
	elif dist >= WAKE_M or _idle_s > _rest_after_s:
		_idle_s += delta
	var resting: bool = _idle_s > _rest_after_s
	if resting and dist < WAKE_M:
		_idle_s = _rest_after_s * 0.4  # awake for a good while after she leaves
		resting = false
		rv.nod(0.6)
		_hello_t = HELLO_GAP_S
		_look_t = lerpf(2.5, 5.0, curious)
	rv.mood = RobotVisual.MOOD_REST if resting else (RobotVisual.MOOD_WAIT if parked and state == CrewTalk.HELP else RobotVisual.MOOD_READY)
	# Looking at Lumi: a look as she comes into range, then in bouts while she stays and it is
	# parked. At work the eyes stay on the job; under way it is one short look and back to the road.
	if near and not _was_near and not resting:
		_look_t = lerpf(1.2, 2.4, curious) if not parked else lerpf(2.5, 5.0, curious)
	_was_near = near
	if _look_t > 0.0:
		_look_t -= delta
		if _look_t <= 0.0:
			_look_t = -lerpf(4.5, 2.0, curious)
	elif _look_t < 0.0:
		_look_t = minf(_look_t + delta, 0.0)
		if _look_t == 0.0 and near and parked and not resting:
			_look_t = lerpf(2.5, 5.0, curious)
	var looking: bool = _look_t > 0.0 and near and state != CrewTalk.WORK and state != CrewTalk.HELLO
	rv.attend = lumi if looking else Vector3.ZERO
	# Hello: Lumi stops right by a parked robot that is awake.
	_hello_t = maxf(0.0, _hello_t - delta)
	if parked and not resting and dist < HELLO_M and lumi_speed < 0.6 and _hello_t <= 0.0:
		_hello_t = HELLO_GAP_S
		_look_t = lerpf(2.5, 5.0, curious)
		rv.attend = lumi
		rv.nod(1.0)

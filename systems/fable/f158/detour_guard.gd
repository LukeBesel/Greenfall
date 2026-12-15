extends "res://robots/sphere/yard_drive.gd"
## [F158] A detour result is only as good as the questions it was asked with. The base class
## checks the robot's position, body, destination, water and bridge when a search comes back.
## It does not check who is asking, how fast the robot now drives or whether the buildings the
## search saw are still the buildings near the route. This subclass keeps a ticket for the one
## search in flight and drops the result on any difference, saying why.
##
## Drop-in: SphereCrew._yard_drive can hold this in place of yard_drive.gd (same calls). Not
## wired into the game; see docs/fable/F158.md for the proposed one-line swap.

## The most searches one robot may ask for towards one destination. A dropped result gives the
## turn back (the base class never asks again for that destination), bounded so a robot whose
## answers always come back stale cannot keep a worker thread busy for ever.
const ASKS_PER_DESTINATION := 3

var _ticket: Dictionary = {}
var _asks: Dictionary = {}  # bot instance id -> [destination, searches started]
## What happened to every finished search: "applied" or the reason it was dropped.
var outcomes: Dictionary = {}
var last_outcome: String = ""


func invalidate() -> void:
	super()
	_asks.clear()


func forget(bot: SphereBot) -> void:
	super(bot)
	_asks.erase(bot.get_instance_id())


func close() -> void:
	super()
	_ticket = {}


func update(crew: SphereCrew) -> void:
	if _task < 0:
		_prune(crew)
		super(crew)
		if _task >= 0:
			_issue(crew)
		return
	if not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var unit: Dictionary = _unit_of(crew, _owner)
	var why: String = verdict(crew, unit)
	if why == "":
		var bot: SphereBot = unit.bot
		_job.path[-1] = _job.end
		bot.go_via(_job.path)
		unit.stall_best = INF
		unit.stall_t = 0.0
		why = "applied"
	elif why in ["speed", "obstacles", "moved"] and _ticket.has("id"):
		# The robot still wants this route and nothing answered it. Let it ask again.
		var asked: Array = _asks.get(_ticket.id, [Vector3.ZERO, 0])
		if int(asked[1]) < ASKS_PER_DESTINATION:
			_checked.erase(_ticket.id)
	outcomes[why] = int(outcomes.get(why, 0)) + 1
	last_outcome = why
	_job = null
	_owner = 0
	_ticket = {}


## "" when the finished search may steer `unit`'s robot, else the first reason it may not.
func verdict(crew: SphereCrew, unit: Dictionary) -> String:
	if _owner == 0 or _ticket.is_empty():
		return "released"  # forget() or invalidate() ran while the search was out
	if _job.path.is_empty():
		return "no_path"
	if unit.is_empty():
		return "gone"
	# The same body under another worker's record, or another record under the same name.
	if not is_same(unit, _ticket.unit) or str(unit.get("name", "")) != _ticket.name or int(unit.get("slot", -1)) != _ticket.slot:
		return "replaced"
	var bot: SphereBot = unit.bot
	if not _eligible(bot, unit) or _destination(bot) != _job.end:
		return "job"
	if bot.body_radius != _job.body:
		return "body"
	# The route's room was sized for the early turn of the speed it was asked at. Slower is
	# safe (it turns later than planned for), faster is not.
	if maxf(1.5, bot.speed * 0.5) > _job.look + 0.001:
		return "speed"
	if not crew.swarm or not same_circles(crew.swarm.obstacles_near(_ticket.mid, _ticket.reach), _job.circles):
		return "obstacles"
	if bot.dir.angle_to(_job.start) * _job.radius > 0.75:
		return "moved"
	if not _safe(crew, bot):
		return "unsafe"
	return ""


static func same_circles(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i: int in a.size():
		if a[i][0] != b[i][0] or float(a[i][1]) != float(b[i][1]):
			return false
	return true


func _unit_of(crew: SphereCrew, id: int) -> Dictionary:
	if id == 0:
		return {}
	for unit: Dictionary in crew.units:
		var bot: Variant = unit.get("bot")
		if is_instance_valid(bot) and (bot as Object).get_instance_id() == id:
			return unit
	return {}


func _issue(crew: SphereCrew) -> void:
	var unit: Dictionary = _unit_of(crew, _owner)
	var metres: float = _job.start.angle_to(_job.end) * _job.radius
	_ticket = {
		"id": _owner, "unit": unit, "name": str(unit.get("name", "")), "slot": int(unit.get("slot", -1)),
		"mid": _job.start.slerp(_job.end, 0.5).normalized(), "reach": metres * 0.5 + 25.0,
	}
	var asked: Array = _asks.get(_owner, [Vector3.ZERO, 0])
	_asks[_owner] = [_job.end, int(asked[1]) + 1 if asked[0] == _job.end else 1]


## Robots that left the crew without forget() (a load replaces every unit) would otherwise
## stay in the two per-robot tables for the rest of the session.
func _prune(crew: SphereCrew) -> void:
	if _checked.size() + _asks.size() <= crew.units.size() * 2:
		return
	var live: Dictionary = {}
	for unit: Dictionary in crew.units:
		var bot: Variant = unit.get("bot")
		if is_instance_valid(bot):
			live[(bot as Object).get_instance_id()] = true
	for table: Dictionary in [_checked, _asks]:
		for id: int in table.keys():
			if not live.has(id):
				table.erase(id)

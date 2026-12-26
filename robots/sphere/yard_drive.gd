extends RefCounted
## One speculative job per crew. The worker only sees a private snapshot.
## Keep the normal route until a safe replacement arrives.
const Planner := preload("res://robots/sphere/footprint_route.gd")
const RANGE_M := 54.0
## A robot with somewhere to go that has stood this long is pinned: the walls round it push it back as
## hard as its goal pulls (the snow ridges on Rime, a nook between two sheds). It used to stand there
## with its wheels turning for eight seconds, drop the job and often take the same one again.
const STOOD_S := 1.5
const STOOD_M := 1.8  # at most; it shuffles to and fro along the wall, the faster the wider
const LOOK_S := 0.5
const AGAIN_S := 5.0
const AFTER_NONE_S := 30.0  # there was no way: the crew's own clock gives the job up meanwhile
const AHEAD_M := 40.0
const CAREFUL_M_S := 2.4  # on the way out: the planned bends are tight
const START_M := 1.3  # a wall's circles are two metres across: less than that is this side of it
const WAY_OUT_EXPAND := 9000
const WAY_OUT_WIDE_M := 40.0  # round the end of a long wall

class Search:
	var start: Vector3
	var end: Vector3
	var radius: float
	var body: float
	var look: float
	var circles: Array
	var path: Array[Vector3] = []
	## The way out of a corner for a robot that stands: brushing a wall is allowed, and so is
	## beginning inside its circle. `rest`: what of the old way comes after it.
	var way_out := false
	var rest: Array[Vector3] = []

	var planner: Planner
	var off := false

	func run() -> void:
		planner = Planner.new(start, radius)
		planner.set_circles(0, circles)
		if way_out:
			planner.max_expand = WAY_OUT_EXPAND
			# First with room for its body; else as near a wall as its middle may go anyway (the
			# circles already stand a metre round a wall, so a real gate looked shut). A start moved
			# further than that lies behind the wall it stands at.
			# The last look goes wide, round the end of a long wall.
			for go: Array in [[body, look, 14.0], [0.0, 0.0, 14.0], [0.0, 0.0, WAY_OUT_WIDE_M]]:
				if off:
					return
				planner.margins = [float(go[2])]
				var out := planner.drive(start, end, go[0], go[1])
				if out.ok and out.start_moved_m < START_M and (not rest.is_empty() or out.goal_moved_m < SphereCrew.ARRIVE_M):
					path = out.path
					return
			return
		var result := planner.drive(start, end, body, look)
		# A snapped goal can leave a robot out of reach of its bale. Also
		# reject tight bends that need slower steering than this bot has.
		if result.ok and not result.tight and result.goal_moved_m == 0.0 and result.start_moved_m == 0.0:
			path = result.path


var _task := -1
var _job: Search
var _owner := 0
var _checked := {}
var _stood := {}  # bot id -> [direction, since when, not again before]
var _look_t := 0.0


func invalidate() -> void:
	_checked.clear()
	_owner = 0


func forget(bot: SphereBot) -> void:
	_checked.erase(bot.get_instance_id())
	_stood.erase(bot.get_instance_id())
	if _owner == bot.get_instance_id():
		_owner = 0


func close() -> void:
	if _task >= 0:
		_job.off = true
		if _job.planner != null:
			_job.planner.max_expand = 0  # leaving the planet does not wait for a long search
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_job = null
	invalidate()


func _destination(bot: SphereBot) -> Vector3:
	return bot.path.back() if not bot.path.is_empty() else bot.goal


func _eligible(bot: SphereBot, unit: Dictionary) -> bool:
	return bot.has_goal() and not bot.working and unit.role != "skim" and unit.mode in ["go", "to_bale", "to_depot", "to_baler", "to_refill"]


func update(crew: SphereCrew) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _job.way_out and _job.path.is_empty() and _stood.has(_owner):
			_stood[_owner][2] = crew._t + AFTER_NONE_S
		if _owner and not _job.path.is_empty():
			for unit: Dictionary in crew.units:
				var bot: SphereBot = unit.bot
				if bot and bot.get_instance_id() == _owner:
					if _job.way_out:
						if _eligible(bot, unit) and _same_way(bot) and _safe(crew, bot):
							if _job.rest.is_empty():
								_job.path[-1] = _job.end
							# The longer way may take its time, but only once: a robot that hangs on
							# it too is given up by the crew's clock as before.
							if unit.get("way_for", Vector3.ZERO) != _destination(bot):
								unit["way_for"] = _destination(bot)
								unit.stall_best = INF
								unit.stall_t = 0.0
							unit["way_out"] = _job.path[-1]
							unit["way_line"] = [bot.dir] + _job.path
							unit["way_at"] = 0
							bot.go_via(_job.path + _job.rest)
					elif _eligible(bot, unit) and _destination(bot) == _job.end and _safe(crew, bot):
						_job.path[-1] = _job.end
						bot.go_via(_job.path)
						unit.stall_best = INF
						unit.stall_t = 0.0
					break
		_job = null
		_owner = 0
		return
	if not crew.swarm or crew.swarm.obstacles.is_empty():
		return
	if _find_pinned(crew):
		return
	for unit: Dictionary in crew.near_units():
		var bot: SphereBot = unit.bot
		if not bot:
			continue
		if not _eligible(bot, unit):
			forget(bot)
			continue
		var end := _destination(bot)
		var id := bot.get_instance_id()
		if _checked.get(id, Vector3.ZERO) == end:
			continue
		var metres := bot.dir.angle_to(end) * crew.surface.radius
		if metres > RANGE_M:
			continue
		_checked[id] = end
		if metres < 3.0 or _bridge(crew, bot):
			continue
		if bot.path.is_empty() and crew._clear_of_walls(bot.dir, end, metres, null, 3.0):
			continue
		_job = Search.new()
		_job.start = bot.dir
		_job.end = end
		_job.radius = crew.surface.radius
		_job.body = _body_of(bot)
		_job.look = maxf(1.5, bot.speed * 0.5)
		# Include every circle that can touch the search box plus steering room.
		var mid := bot.dir.slerp(end, 0.5).normalized()
		_job.circles = crew.swarm.obstacles_near(mid, metres * 0.5 + 25.0).duplicate(true)
		_owner = id
		_task = WorkerThreadPool.add_task(_job.run, false, "Yard detour")
		return


## Looks twice a second for a robot that stands though it has a goal, and starts a search for it.
func _find_pinned(crew: SphereCrew) -> bool:
	if crew._t < _look_t:
		return false
	_look_t = crew._t + LOOK_S
	var worst: Dictionary = {}
	var since := crew._t - STOOD_S
	for unit: Dictionary in crew.near_units():
		var bot: SphereBot = unit.bot
		if not bot:
			continue
		var id := bot.get_instance_id()
		if not _eligible(bot, unit):
			_stood.erase(id)
			continue
		var was: Array = _stood.get(id, [])
		if was.is_empty() or bot.dir.angle_to(was[0]) * crew.surface.radius > minf(STOOD_M, bot.speed * 0.5):
			_stood[id] = [bot.dir, crew._t, was[2] if not was.is_empty() else 0.0]
		elif was[1] <= since and crew._t >= was[2] and not _bridge(crew, bot):
			worst = unit
			since = was[1]
	if worst.is_empty():
		return false
	var pinned: SphereBot = worst.bot
	_stood[pinned.get_instance_id()][2] = crew._t + AGAIN_S
	var way: Array[Vector3] = [pinned.goal]
	way.append_array(pinned.path)
	var search := Search.new()
	search.way_out = true
	search.start = pinned.dir
	search.radius = crew.surface.radius
	# As much of its way as one search can hold; the rest follows unchanged.
	var from := pinned.dir
	var gone := 0.0
	while not way.is_empty():
		var leg := from.angle_to(way[0]) * search.radius
		if gone + leg > AHEAD_M:
			if gone < 8.0:
				search.end = from.slerp(way[0], (AHEAD_M - gone) / leg).normalized()
			break
		gone += leg
		from = way.pop_front()
		search.end = from
	search.rest = way
	search.body = _body_of(pinned)
	search.look = 1.5
	var mid := pinned.dir.slerp(search.end, 0.5).normalized()
	search.circles = crew.swarm.obstacles_near(mid, pinned.dir.angle_to(search.end) * search.radius * 0.5 + WAY_OUT_WIDE_M + 20.0).duplicate(true)
	# The trash heaps it steers round, too, but not one its way ends in.
	for heap: Array in crew.swarm.heaps:
		if search.end.distance_to(heap[0]) * search.radius > float(heap[1]) + search.body:
			search.circles.append(heap)
	_job = search
	_owner = pinned.get_instance_id()
	_task = WorkerThreadPool.add_task(_job.run, false, "Way out")
	return true


## Whether the robot still goes where it went when the search began (it may have passed a point).
func _same_way(bot: SphereBot) -> bool:
	var to: Vector3 = _job.end if _job.rest.is_empty() else _job.rest[-1]
	return _destination(bot) == to


const ONWARD_M := 0.5  # guide() steers this far along the line


## On the way out the walls no longer push it (the plan keeps clear of them), it drives slowly and it
## keeps to the planned line: a robot passes each point a metre and a half early, and that cut every
## bend round a wall's end into the wall.
static func guide(unit: Dictionary, bot: SphereBot, dt: float) -> void:
	if not unit.has("way_out"):
		return
	var end: Vector3 = unit["way_out"]
	if not (bot.goal == end or bot.path.has(end)):
		leave(unit, bot)
		return
	bot.avoid_static = false
	if not unit.has("way_speed"):
		unit["way_speed"] = bot.speed
		bot.speed = minf(bot.speed, CAREFUL_M_S)
	var line: Array = unit["way_line"]
	var at: int = unit["way_at"]
	var best := bot.dir
	var off := INF
	for k: int in range(at, mini(at + 4, line.size() - 1)):  # onward only
		var leg: Vector3 = line[k + 1] - line[k]
		var f := clampf((bot.dir - (line[k] as Vector3)).dot(leg) / maxf(leg.length_squared(), 1e-14), 0.0, 1.0)
		var p: Vector3 = (line[k] as Vector3) + leg * f
		var d := p.distance_squared_to(bot.dir)
		if d < off:
			off = d
			best = p
			unit["way_at"] = k
	off = sqrt(off) * bot.surface.radius
	if off > 0.02 and off < 3.0 and bot.held_t < 0.3:  # not into the thing that holds it
		# Back to the line a little further on: straight back to it, a robot cutting a tight bend round a
		# heap was drawn out as fast as it drove in, and stood there.
		var on: int = unit["way_at"]
		var ahead := ONWARD_M / bot.surface.radius
		while on < line.size() - 1 and ahead > 0.0:
			var leg: Vector3 = (line[on + 1] as Vector3) - best
			best += leg.limit_length(ahead)
			ahead -= leg.length()
			on += 1
		off = best.distance_to(bot.dir) * bot.surface.radius
		bot.dir = bot.dir.lerp(best, minf(1.0, bot.speed * dt / off)).normalized()
		bot.heading = SphereMath.tangent_dir(bot.heading, bot.dir)


## Its new speed after an upgrade. On the way out it still takes the bends carefully and has the new
## speed afterwards: leave() used to put the old one back.
static func cruise(unit: Dictionary, bot: SphereBot, speed: float) -> void:
	if unit.has("way_speed"):
		unit["way_speed"] = speed
		speed = minf(speed, CAREFUL_M_S)
	bot.speed = speed


static func leave(unit: Dictionary, bot: SphereBot) -> void:
	if unit.has("way_speed"):
		bot.speed = float(unit["way_speed"])
	unit.erase("way_speed")
	unit.erase("way_out")
	unit.erase("way_line")
	unit.erase("way_at")


## Half the width of the robot as drawn, and a hand's breadth.
static func _body_of(bot: SphereBot) -> float:
	return bot.body_radius if bot.hull.is_empty() else maxf(bot.body_radius, float(bot.hull[0]) + 0.1)


func _bridge(crew: SphereCrew, bot: SphereBot) -> bool:
	if not crew.crossing:
		return false
	if crew.crossing.crosses(crew.grid.cell_at(bot.dir), crew.grid.cell_at(_destination(bot))):
		return true
	if crew.crossing.on_deck(bot.dir) or crew.crossing.on_deck(bot.goal):
		return true
	for point: Vector3 in bot.path:
		if crew.crossing.ramps.has(point) or crew.crossing.on_deck(point):
			return true
	return false


func _safe(crew: SphereCrew, bot: SphereBot) -> bool:
	if bot.dir.angle_to(_job.start) * _job.radius > 0.75 or _body_of(bot) != _job.body or _bridge(crew, bot):
		return false
	var hint := crew.grid.cell_at(bot.dir)
	var prev := bot.dir
	for point: Vector3 in _job.path:
		hint = crew.grid.cell_at_from(point, hint)
		if crew.cells.state[hint] == 5 or (crew.crossing and crew.crossing.on_deck(point)):
			return false
		if prev.angle_to(point) * _job.radius > 1.6:
			return false
		prev = point
	return true

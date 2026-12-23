extends RefCounted
## One speculative job per crew. The worker only sees a private snapshot.
## Keep the normal route until a safe replacement arrives.
const Planner := preload("res://robots/sphere/footprint_route.gd")
const RANGE_M := 54.0

class Search:
	var start: Vector3
	var end: Vector3
	var radius: float
	var body: float
	var look: float
	var circles: Array
	var path: Array[Vector3] = []

	func run() -> void:
		var planner := Planner.new(start, radius)
		planner.set_circles(0, circles)
		var result := planner.drive(start, end, body, look)
		# A snapped goal can leave a robot out of reach of its bale. Also
		# reject tight bends that need slower steering than this bot has.
		if result.ok and not result.tight and result.goal_moved_m == 0.0 and result.start_moved_m == 0.0:
			path = result.path


var _task := -1
var _job: Search
var _owner := 0
var _checked := {}


func invalidate() -> void:
	_checked.clear()
	_owner = 0


func forget(bot: SphereBot) -> void:
	_checked.erase(bot.get_instance_id())
	if _owner == bot.get_instance_id():
		_owner = 0


func close() -> void:
	if _task >= 0:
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
		if _owner and not _job.path.is_empty():
			for unit: Dictionary in crew.units:
				var bot: SphereBot = unit.bot
				if bot and bot.get_instance_id() == _owner:
					if _eligible(bot, unit) and _destination(bot) == _job.end and _safe(crew, bot):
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
		_job.body = bot.body_radius
		_job.look = maxf(1.5, bot.speed * 0.5)
		# Include every circle that can touch the search box plus steering room.
		var mid := bot.dir.slerp(end, 0.5).normalized()
		_job.circles = crew.swarm.obstacles_near(mid, metres * 0.5 + 25.0).duplicate(true)
		_owner = id
		_task = WorkerThreadPool.add_task(_job.run, false, "Yard detour")
		return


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
	if bot.dir.angle_to(_job.start) * _job.radius > 0.75 or bot.body_radius != _job.body or _bridge(crew, bot):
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

extends RefCounted
## [F158] A real SphereCrew with one detour search in flight, the things that can happen to the
## asking robot before the answer lands, and an oracle for whatever route it ends up with.
## Used by tests/test_fable_158.gd. No game file is changed: the crew's planner is swapped on
## the test's own crew only.

const Guard := preload("res://systems/fable/f158/detour_guard.gd")
const Planner := preload("res://robots/sphere/footprint_route.gd")
## The planner works on a flat patch of the globe; its routes hold their room to a few cm.
const TOLERANCE_M := 0.08

const EVENTS: Array[String] = ["none", "faster", "slower", "same_place", "other_place", "unloaded", "demote_promote",
	"continue", "build_on_route", "build_far", "range", "nudge", "moved", "none"]


class Rig:
	var crew: SphereCrew
	var drive: RefCounted
	var grid: SphereGrid
	var focus: Node3D
	var asked_end: Vector3
	var asked_id: int = 0
	var asked_unit: Dictionary
	var far_group: Array = []

	func _init(g: SphereGrid, t: SphereTerrain, guarded: bool) -> void:
		grid = g
		var cells := SphereCells.new(g.cell_count())
		var surface := SphereSurface.new(g.radius_m)
		surface.height_fn = t.height
		surface.cell_fn = func(p: Vector3, _h: int) -> int: return g.cell_at(p)
		surface.center_fn = func(c: int) -> Vector3: return g.centers[c]
		crew = SphereCrew.new()
		crew.visuals = false
		crew.set_meta("f158_cells", cells)
		crew.set_meta("f158_surface", surface)
		if guarded:
			crew._yard_drive = Guard.new()
		drive = crew._yard_drive

	func ready() -> void:
		var surface: SphereSurface = crew.get_meta("f158_surface")
		crew.setup(grid, crew.get_meta("f158_cells"), null, surface, SphereSwarm.new(surface))
		crew.hub_cell = 100
		crew.depot_cell = 100
		crew.set_process(false)

	func close() -> void:
		drive.close()

	func body(unit: Dictionary) -> SphereBot:
		if unit.bot == null:
			crew._promote(unit)
		(unit.bot as SphereBot).set_process(false)
		return unit.bot

	## One robot 18 m from its destination with a machine half way: the search starts.
	func ask(kind: String, mode: String = "go", circles: Array = []) -> SphereBot:
		var unit := crew.spawn(kind, 0, 100)
		var bot := body(unit)
		var start := bot.dir
		var heading := SphereMath.any_perpendicular(start)
		var end: Vector3 = SphereMath.advance(start, heading, 18.0 / crew.surface.radius)[0]
		if circles.is_empty():
			circles = [[SphereMath.advance(start, heading, 9.0 / crew.surface.radius)[0], 1.3]]
		crew.set_obstacles("f158", circles)
		crew._refresh_swarm_obstacles(0.0)
		bot.heading = heading
		bot.go_via([end])
		unit.mode = mode
		drive.update(crew)
		asked_end = end
		asked_id = bot.get_instance_id()
		asked_unit = unit
		return bot

	## The same trip, with a second building group whose first shape is a long way off: out of
	## the crew's obstacle range until Lumi walks towards it, while one of its shapes stands
	## beside the machine, where the detour will pass.
	func ask_between_groups() -> SphereBot:
		focus = Node3D.new()
		crew.add_child(focus)
		crew.focus = focus
		var at: Vector3 = grid.centers[100]
		var heading := SphereMath.any_perpendicular(at)
		var side := at.cross(heading).normalized()
		var mid: Vector3 = SphereMath.advance(at, heading, 9.0 / crew.surface.radius)[0]
		# Lumi stands 150 m behind the robot; the group's anchor is 380 m ahead of it.
		focus.position = crew.surface.ground(SphereMath.advance(at, -heading, 150.0 / crew.surface.radius)[0])
		var anchor: Vector3 = SphereMath.advance(at, heading, 380.0 / crew.surface.radius)[0]
		far_group = [[anchor, 1.0]]
		for s: float in [-1.0, 1.0]:
			for off: float in [2.6, 4.4]:
				far_group.append([SphereMath.advance(mid, side * s, off / crew.surface.radius)[0], 1.0])
		crew.set_obstacles("f158_far", far_group)
		var bot := ask("haulbug")
		return bot

	func walk_focus_into_range() -> void:
		var at: Vector3 = grid.centers[100]
		var heading := SphereMath.any_perpendicular(at)
		focus.position = crew.surface.ground(SphereMath.advance(at, heading, 20.0 / crew.surface.radius)[0])
		crew._refresh_swarm_obstacles(2.1)

	## The live upgrade as SphereFleet.upgrade_tier applies it to a visible robot.
	func faster(unit: Dictionary) -> bool:
		var kind: String = unit.type
		var now: float = (unit.bot as SphereBot).speed
		for tier: int in range(int(unit.tier) + 1, Economy.robot_tiers.size()):
			if SphereRobotKinds.speed(kind, tier) > now + 0.5:
				unit.tier = tier
				unit.rec.speed = SphereRobotKinds.speed(kind, tier)
				SphereRobotKinds.apply(unit.bot, kind, tier)
				return true
		return false

	func finish(test: Node) -> void:
		var deadline := Time.get_ticks_msec() + 8000
		while drive._task >= 0 and not WorkerThreadPool.is_task_completed(drive._task) and Time.get_ticks_msec() < deadline:
			await test.get_tree().process_frame
		drive.update(crew)

	## The room the robot's speed and body need round a corner (the planner's own rule).
	func need(bot: SphereBot) -> float:
		return Planner.drive_room(bot.body_radius, maxf(1.5, bot.speed * 0.5))

	## The least room the robot's current route keeps from the buildings as they are now.
	func room(bot: SphereBot) -> float:
		var line: Array[Vector3] = [bot.goal]
		line.append_array(bot.path)
		var least := INF
		var r: float = crew.surface.radius
		for i: int in line.size() - 1:
			var steps: int = maxi(1, ceili(line[i].angle_to(line[i + 1]) * r / 0.1))
			for k: int in steps + 1:
				var p: Vector3 = line[i].slerp(line[i + 1], float(k) / float(steps))
				for o: Array in crew.swarm.obstacles:
					least = minf(least, p.angle_to(o[0]) * r - float(o[1]))
		return least


static func episode(rig: Rig, seed_n: int, tally: Dictionary, test: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 158000 + seed_n
	var kind: String = ["haulbug", "scoopie", "scrap_cutter", "multibot"][rng.randi() % 4]
	var two_groups: bool = rng.randi() % 4 == 0
	var bot: SphereBot = rig.ask_between_groups() if two_groups else rig.ask(kind, ["go", "to_bale", "to_depot"][rng.randi() % 3])
	if rig.drive._task < 0:
		return
	tally.episodes += 1
	var start: Vector3 = bot.dir
	var crew: SphereCrew = rig.crew
	var happened: Array[String] = []
	for n: int in 1 + rng.randi() % 3:
		var ev: String = EVENTS[rng.randi() % EVENTS.size()]
		var unit: Dictionary = crew.units[0]
		var live: SphereBot = unit.bot
		happened.append(ev)
		match ev:
			"faster":
				if live:
					rig.faster(unit)
			"slower":
				if live:
					live.speed *= 0.6  # the slow lane sweep (unit.spd0) and its like
			"same_place":
				if live:
					crew._drop_job(unit)
					live.go_via([rig.asked_end])
					unit.mode = "to_bale"
			"other_place":
				if live:
					crew._drop_job(unit)
					live.go_via([rig.grid.centers[300 + rng.randi() % 50]])
					unit.mode = "go"
			"unloaded":
				crew._drop_job(unit)
			"demote_promote":
				if live:
					crew._demote(unit)
				var again := rig.body(unit)
				again.dir = start
				again.go_via([rig.asked_end])
				unit.mode = "go"
			"continue":
				crew.from_dict(crew.to_dict())
				var made := rig.body(crew.units[0])
				made.dir = start
				made.go_via([rig.asked_end])
				crew.units[0].mode = "go"
			"build_on_route":
				var mid: Vector3 = start.slerp(rig.asked_end, 0.5).normalized()
				var side: Vector3 = SphereMath.any_perpendicular(mid).rotated(mid, rng.randf() * TAU)
				crew.set_obstacles("f158_new", [[SphereMath.advance(mid, side, rng.randf_range(1.8, 4.5) / crew.surface.radius)[0], 1.0]])
				crew._refresh_swarm_obstacles(0.0)
			"build_far":
				crew.set_obstacles("f158_new", [[rig.grid.centers[400], 2.0]])
				crew._refresh_swarm_obstacles(0.0)
			"range":
				if two_groups:
					rig.walk_focus_into_range()
			"nudge":
				if live:
					live.dir = SphereMath.advance(live.dir, live.heading, 0.3 / crew.surface.radius)[0]
			"moved":
				if live:
					live.dir = SphereMath.advance(live.dir, live.heading, 2.0 / crew.surface.radius)[0]
	await rig.finish(test)
	for unit: Dictionary in crew.units:
		var now: SphereBot = unit.bot
		if now == null or now.path.is_empty():
			continue
		tally.applied += 1
		var fault := ""
		if now.get_instance_id() != rig.asked_id or not is_same(unit, rig.asked_unit):
			fault = "wrong_robot"
		elif now.path.back() != rig.asked_end:
			fault = "wrong_place"
		else:
			var short: float = rig.need(now) - rig.room(now)
			if short > TOLERANCE_M:
				fault = "short_room"
				tally.worst_short_m = maxf(tally.worst_short_m, snappedf(short, 0.01))
		if fault != "":
			tally[fault] += 1
			var key := ",".join(happened)
			tally.by[key] = int(tally.by.get(key, 0)) + 1

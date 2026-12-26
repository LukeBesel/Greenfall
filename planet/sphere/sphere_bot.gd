class_name SphereBot
extends Node3D
## [smove] A robot on a planet, kinematic (no physics body): it lives as a unit direction `dir`
## and a tangent `heading`, sits on SphereSurface.ground(dir) and is tilted onto the terrain
## normal. It travels great circles toward a goal (a point, or a path of cell centres from a
## cell graph), with local avoidance of other bots and of static obstacles, and turns smoothly.
## Far from the player a bot can be turned into a record (to_record) and advanced cheaply by
## SphereCrewSim, then rebuilt (from_record) when it streams back in.
##
## Cell-graph hooks (all optional; the orbit prototype's OrbitWorld already has these shapes):
##   graph.claim_dirty(cell: int, hub: int, rings: int) -> int     next work cell or -1
##   graph.path(from_cell: int, to_cell: int) -> PackedInt32Array  cell path (incl. both ends)
##   graph.work_cell(cell: int, left: float)                      write back remaining junk
##   graph.junk_left(cell: int) -> float                           0..1 remaining
##   graph.release(cell: int)
## plus SphereSurface.cell_at / cell_dir for point <-> cell.

signal arrived
signal cell_done(cell: int)

const BellfordRoute := preload("res://robots/sphere/bellford_route.gd")
var crossing: BellfordRoute
var surface: SphereSurface
var swarm: SphereSwarm
var graph: Object
var dir := Vector3.UP
var heading := Vector3.FORWARD
var speed: float = 3.2
var charge: float = 1.0  # on top of it, after a Recharge Pad (automation/outposts.gd charge_mult)
var turn_rate: float = 3.5
var body_radius: float = 0.7
var hover: float = 0.0
var tilt: float = 0.7  # 0 = stand radial, 1 = fully on the terrain normal
var hub_cell: int = -1
var cell: int = -1
var work_rate: float = 0.06
var visual: Node3D
var moving_speed: float = 0.0
var working: bool = false
var cleaned: int = 0
## Current goal (unit direction) and remaining waypoints (unit directions; goal = last).
var goal := Vector3.ZERO
var path: Array[Vector3] = []
var stop_m: float = 0.4
var _target_cell: int = -1
var _normal := Vector3.UP
var _stuck_t: float = 0.0
var _last_d: float = 0.0
var _desired_s := Vector3.ZERO  # [orbC] smoothed steering target
## [orbC] Steer round static obstacles (buildings); off for short moves next to a wall.
var avoid_static: bool = true
## [v6crew] The side kept while passing another robot (+1 / -1, 0 none) and for how long still.
const DODGE_HOLD_S: float = 1.2
var _dodge_s: float = 0.0
var _dodge_t: float = 0.0
var _wall_o := Vector3.ZERO
var _wall_radius := 0.0
var _wall_s: float = 0.0
## Its drawn body (BotHull) and what it did with it: how long something has held it, and for how long still
## it may pass through things because there was no way round.
var kind: String = ""
var hull: Array = []
var held_t: float = 0.0
var _held_at := Vector3.ZERO
var was_held := false
var free_t: float = 0.0
var free_all := false  # through walls too
var _freed_t: float = 0.0
var moved_from := Vector3.ZERO
var _lumi_near := false
## [v6crew] Turn on the spot at this rate (rad/s) while standing (a new robot looking around).
var look_turn: float = 0.0


func setup(p_surface: SphereSurface, p_dir: Vector3, p_heading: Vector3 = Vector3.ZERO) -> void:
	surface = p_surface
	dir = p_dir.normalized()
	heading = SphereMath.tangent_dir(p_heading if p_heading != Vector3.ZERO else SphereMath.any_perpendicular(dir), dir)
	_normal = surface.ground_normal(dir)
	_asked_dir = Vector3.ZERO  # another surface may lie elsewhere under the same direction
	_apply_transform(0.0)


## Builds a RobotVisual of `type_id` as the body (optional; tests run without visuals).
func add_visual(type_id: String, look: String = "salvage", worker_id: String = "") -> void:
	var rv := RobotVisual.new()
	rv.worker_id = worker_id
	add_child(rv)
	rv.build(type_id, look)
	visual = rv
	hover = 0.06 if rv.hover else 0.0


## Go to a world point (great circle, avoidance on the way).
func go_to_point(p: Vector3) -> void:
	path.clear()
	goal = surface.up_at(p)


## Go to a far point through waypoints (unit directions), e.g. SpherePath.to_dirs().
func go_via(dirs: Array[Vector3]) -> void:
	path = dirs.duplicate()
	if not path.is_empty():
		goal = path.pop_front()


func distance_to_goal() -> float:
	if goal == Vector3.ZERO:
		return 0.0
	var d: float = dir.angle_to(goal) * surface.radius
	var prev: Vector3 = goal
	for w: Vector3 in path:
		d += prev.angle_to(w) * surface.radius
		prev = w
	return d


func has_goal() -> bool:
	return goal != Vector3.ZERO


## A robot behind the camera moves every third frame, by the whole time since its last move.
const UNSEEN_EVERY: int = 3
const UNSEEN_MOST_S: float = 0.15  # never a longer move than this because of it
const UNSEEN_FROM_M: float = 10.0
var _owed: float = 0.0


func _process(delta: float) -> void:
	_owed += delta
	if _owed + delta <= UNSEEN_MOST_S and (Engine.get_process_frames() + get_index()) % UNSEEN_EVERY != 0 and _unseen():
		return
	var ht: int = Hitch.t()
	step(_owed)
	_owed = 0.0
	Hitch.mark("robot bodies", ht)


func _unseen() -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) < UNSEEN_FROM_M * UNSEEN_FROM_M:
		return false
	return not cam.is_position_in_frustum(global_position) and not cam.is_position_in_frustum(global_position + dir * 1.2)


func step(delta: float) -> void:
	if surface == null:
		return
	if graph and not has_goal() and not working:
		_think_graph()
	# A bale Lumi left on the bridge can be the last point before the exit.
	if crossing != null and (crossing.ramps.has(goal) or crossing.on_deck(goal)):
		var distance := dir.angle_to(goal) * surface.radius
		if distance < 8.0 or crossing.on_deck(dir):
			_follow_span(distance, delta)
			return
	var desired: Vector3 = heading
	var spd: float = 0.0
	if has_goal():
		var d_m: float = dir.angle_to(goal) * surface.radius
		var last: bool = path.is_empty()
		if (last and d_m <= stop_m) or (not last and d_m <= maxf(1.5, speed * 0.5)):
			if last:
				dir = goal if d_m < 0.05 else dir
				goal = Vector3.ZERO
				arrived.emit()
				_on_arrived()
			else:
				goal = path.pop_front()
		if has_goal():
			# Look one waypoint ahead so corners round off instead of zig-zagging cell to cell.
			var aim: Vector3 = goal
			if not path.is_empty() and d_m < 6.0:
				aim = SphereMath.slerp_safe(goal, path[0], clampf(1.0 - d_m / 6.0, 0.0, 1.0) * 0.5)
			desired = SphereSteer.seek(dir, aim, heading)
			spd = speed * charge * (SphereSteer.arrive(d_m, stop_m, 2.0) if path.is_empty() else 1.0)
			if path.is_empty():
				# The turning circle (speed / turn_rate) must fit in the gap left, or a fast robot (a
				# Haul Bug with its speed upgrades) circles a goal beside it and never gets there.
				spd = minf(spd, maxf(turn_rate * d_m * 0.5, 0.3))
	var round_me: Array[SphereBot] = []
	_lumi_near = false
	if swarm:
		# [perf] Who is near is looked up once: their places for the spacing, themselves for the dodge.
		round_me = swarm.neighbor_bots(self, 8.0)
		var near: Array[Vector3] = []
		for nb: SphereBot in round_me:
			near.append(nb.dir)
		var sep: Vector3 = SphereSteer.separation(dir, near, body_radius * 2.6, surface.radius)
		# Other bots ahead are steered around like obstacles (both keep right on a head-on).
		var obs: Array = swarm.obstacles_round(self, SphereSwarm.NEARBY_M) if avoid_static else []
		if avoid_static and not swarm.heaps.is_empty() and has_goal():
			obs = obs + _heaps_ahead()
		# [orbC] Bots driving the same way (a convoy) only keep their spacing; dodging them made
		# both weave side to side. Oncoming and parked bots are still steered round.
		var bots: Array = []
		for nb: SphereBot in round_me:
			if nb.moving_speed > 0.3 and nb.heading.dot(heading) > 0.6:
				continue
			bots.append([nb.dir, body_radius])
		_lumi_near = not hull.is_empty() and BotHull.meets_lumi(self)
		if _lumi_near:
			bots.append(swarm.lumi)
		# [v6crew] Passing a robot or a prop: pick a side once and keep it for DODGE_HOLD_S, so a Haul
		# Bug driving past a working Scoopie or a bin by the Depot doesn't swing left-right-left as
		# the centres line up. Use one side for overlapping pieces of the same wall so their pushes
		# cannot cancel. Separate walls still let a bot thread a corridor between them.
		_dodge_t -= delta
		# The side is judged along the way to the goal (steady), not the heading (it swings).
		# [g11] The push itself too: measured along the heading it fell away as soon as the robot had
		# turned off the obstacle, the robot turned back at it, and so on (a shimmy past every lamp
		# post and every robot it met: one steering reversal a frame, --bot-motion --motion-debug).
		var way: Vector3 = SphereMath.tangent_dir(desired, dir, heading) if spd > 0.0 else heading
		if _dodge_t <= 0.0:
			_dodge_s = SphereSteer.nearest_ahead(dir, way, bots, 4.0, body_radius, surface.radius)[1]
			var wa: Array = SphereSteer.nearest_ahead(dir, way, obs, 4.0, body_radius, surface.radius)
			_wall_s = float(wa[1])
			_wall_o = Vector3.ZERO
			if _wall_s != 0.0:
				var first: Array = obs[int(wa[0])]
				_wall_o = first[0]
				_wall_radius = float(first[1])
				# A post on the opposite side of the line to the back wall can
				# point into the building. Use the widest blocking piece to choose.
				for piece: Array in obs:
					var radius := float(piece[1])
					if radius <= _wall_radius or _wall_o.distance_to(piece[0]) * surface.radius > _wall_radius + radius:
						continue
					var side := float(SphereSteer.nearest_ahead(dir, way, [piece], 4.0 + _wall_radius, body_radius, surface.radius)[1])
					if side != 0.0:
						_wall_s = side
						_wall_o = piece[0]
						_wall_radius = radius
			if _dodge_s != 0.0 or _wall_s != 0.0:
				_dodge_t = DODGE_HOLD_S
		var free_obs: Array = obs
		var held: Array = []
		if _wall_o != Vector3.ZERO:
			free_obs = []
			for o: Array in obs:
				var span := (_wall_radius + float(o[1])) / surface.radius
				if (o[0] as Vector3).distance_squared_to(_wall_o) <= span * span:
					held.append(o)
				else:
					free_obs.append(o)
		var av: Vector3 = SphereSteer.avoid(dir, way, free_obs, 4.0, body_radius, surface.radius)
		if not held.is_empty():
			av += SphereSteer.avoid(dir, way, held, 4.0, body_radius, surface.radius, _wall_s)
		if not bots.is_empty():
			av += SphereSteer.avoid(dir, way, bots, 4.0, body_radius, surface.radius, _dodge_s)
		if spd > 0.0:
			desired = (desired + sep * 1.6 + av).normalized() if (desired + sep * 1.6 + av).length() > 0.01 else desired
		elif sep.length() > 0.05:  # parked bots shuffle apart
			desired = sep.normalized()
			spd = speed * 0.3 * minf(1.0, sep.length())
	# [orbC] Low-pass the steering target so separation / avoidance pushes can't flip it frame to frame.
	if _desired_s == Vector3.ZERO or delta <= 0.0:
		_desired_s = desired
	else:
		_desired_s = SphereMath.tangent_dir(SphereMath.slerp_safe(SphereMath.tangent_dir(_desired_s, dir, heading), desired, SphereMath.damp(10.0, delta)), dir, heading)
	desired = _desired_s
	heading = SphereSteer.turn(dir, heading, desired, turn_rate, delta)
	if look_turn != 0.0 and spd <= 0.0:  # [v6crew]
		heading = SphereMath.tangent_dir(heading.rotated(dir, look_turn * delta), dir, heading)
		_desired_s = heading
	# Slow down while turning hard so bots carve instead of sliding sideways.
	var align: float = clampf(heading.dot(SphereMath.tangent_dir(desired, dir, heading)), 0.0, 1.0)
	spd *= lerpf(0.35, 1.0, align)
	if spd > 0.0 and _lumi_near:
		spd *= _room_for_lumi()
	moving_speed = lerpf(moving_speed, spd, SphereMath.damp(6.0, delta))
	moved_from = dir
	if moving_speed > 0.001:
		var adv: Array = SphereMath.advance(dir, heading, moving_speed * delta / surface.radius)
		dir = adv[0]
		heading = SphereMath.tangent_dir(adv[1], dir, heading)
		_keep_out()
	if swarm != null and not hull.is_empty():
		_keep_apart(round_me, delta)
	if working and _target_cell >= 0 and graph:
		var left: float = float(graph.call("junk_left", _target_cell)) - work_rate * delta
		if SphereCells.clean_left(left):  # [v2feel] the shared clean rule: the last 5% sweeps away
			left = 0.0
		graph.call("work_cell", _target_cell, maxf(left, 0.0))
		if left <= 0.0:
			graph.call("release", _target_cell)
			cell_done.emit(_target_cell)
			cleaned += 1
			_target_cell = -1
			working = false
	_apply_transform(delta)
	if visual and visual.has_method("animate"):
		visual.call("animate", moving_speed, working, delta)


## Stay in the assigned lane through the narrow crossing. Normal avoidance and corner
## smoothing resume on the far ramp. A large frame can reach the next point, never skip it.
func _follow_span(distance: float, delta: float) -> void:
	if distance > 0.001:
		heading = SphereMath.heading_to(dir, goal, heading)
	moving_speed = speed * charge
	if distance <= moving_speed * delta:
		dir = goal
		goal = path.pop_front() if not path.is_empty() else Vector3.ZERO
	else:
		dir = SphereMath.advance(dir, heading, moving_speed * delta / surface.radius)[0]
	heading = SphereMath.tangent_dir(heading, dir)
	_desired_s = heading
	_apply_transform(delta)
	if visual and visual.has_method("animate"):
		visual.call("animate", moving_speed, working, delta)


## The trash heaps near it, but not the one its goal lies in (a piece to take, a bale at its foot).
var _heaps: Array = []
var _heaps_src: Array = []
var _heaps_at := Vector3.ZERO
var _heaps_goal := Vector3.ZERO


func _heaps_ahead() -> Array:
	if not is_same(_heaps_src, swarm.heaps) or goal != _heaps_goal or _heaps_at.distance_to(dir) * surface.radius > 4.0:
		_heaps_src = swarm.heaps
		_heaps_at = dir
		_heaps_goal = goal
		_heaps = []
		for h: Array in _heaps_src:
			var wide: float = float(h[1]) / surface.radius
			if dir.distance_to(h[0]) < wide + 13.0 / surface.radius and goal.distance_to(h[0]) > wide + body_radius / surface.radius:
				_heaps.append(h)
	return _heaps


## Slower the nearer Lumi stands before it, down to a standstill at arm's length.
const BRAKE_M: float = 1.6


func _room_for_lumi() -> float:
	var to: Vector3 = SphereMath.tangent((swarm.lumi[0] as Vector3) - dir, dir) * surface.radius
	var ahead: float = to.dot(heading)
	if ahead <= 0.0 or (to - heading * ahead).length() > float(hull[0]) + float(swarm.lumi[1]):
		return 1.0
	return clampf((ahead - float(hull[1]) - float(swarm.lumi[1])) / BRAKE_M, 0.12, 1.0)


## Its body stays out of solid things, the other robots and Lumi (BotHull). One that is held by a thing
## for good, with somewhere to go, may pass it for a moment: the crew's routes know no single crate.
func _keep_apart(round_me: Array[SphereBot], delta: float) -> void:
	free_t = maxf(0.0, free_t - delta)
	_freed_t = maxf(0.0, _freed_t - delta)
	var held := BotHull.settle(self, round_me, _lumi_near, dir.distance_to(moved_from) * surface.radius, delta)
	# Held: something touches it and it stays within half a metre.
	if not has_goal() or _held_at.distance_to(dir) * surface.radius > 0.5:
		_held_at = dir
		held_t = 0.0
	elif held:
		held_t += delta
		if held_t > BotHull.HELD_S and not working:  # at work it reaches over (SphereCrew.HELD_REACH_M)
			free_all = _freed_t > 0.0
			_freed_t = 0.0 if free_all else BotHull.HELD_S + BotHull.FREE_S + 1.5
			held_t = 0.0
			free_t = BotHull.FREE_S


## A robot never ends a step inside a building's circle. Steering only leans away from walls, and
## a crowd at a yard (separation from the robots behind, a goal by the wall) could still shove one
## into the Bot Bay or the bin (walk_stations "no robot stands inside a yard machine", seen on
## Garden Row on busy CI runners). A goal inside the same circle moves to its edge too, so the
## robot can still arrive there.
const KEEP_OUT_M: float = 0.02


func _keep_out() -> void:
	if swarm == null:
		return
	for o: Array in swarm.obstacles_round(self, KEEP_OUT_M):
		var c: Vector3 = o[0]
		var r: float = float(o[1]) + KEEP_OUT_M
		var dm: float = dir.angle_to(c) * surface.radius
		if dm >= r:
			continue
		var away: Vector3 = SphereMath.tangent_dir(dir - c, dir, heading)
		dir = SphereMath.advance(dir, away, (r - dm) / surface.radius)[0]
		heading = SphereMath.tangent_dir(heading, dir, away)
		if has_goal() and goal.angle_to(c) * surface.radius < r:
			var gaway: Vector3 = SphereMath.tangent_dir(goal - c, goal, away)
			goal = SphereMath.advance(goal, gaway, (r - goal.angle_to(c) * surface.radius) / surface.radius)[0]


func _think_graph() -> void:
	var here: int = surface.cell_at(global_position, cell)
	if here >= 0:
		cell = here
	_target_cell = int(graph.call("claim_dirty", cell, hub_cell, 9))
	if _target_cell < 0:
		return
	var cells: PackedInt32Array = graph.call("path", cell, _target_cell)
	var dirs: Array[Vector3] = []
	for i: int in range(1, cells.size()):
		dirs.append(surface.cell_dir(cells[i]))
	if dirs.is_empty():
		dirs.append(surface.cell_dir(_target_cell))
	go_via(dirs)


func _on_arrived() -> void:
	if graph and _target_cell >= 0:
		working = true


## [perf] The ground under the spot this robot asked about last. Most of a crew cleans, loads or
## waits on the spot, and asked for four heights of the same place in every frame. The planet's
## ground never changes once it is built.
var _asked_dir := Vector3.ZERO
var _asked_fn: Callable
var _asked_at := Vector3.ZERO
var _asked_n := Vector3.UP


func _apply_transform(delta: float) -> void:
	if crossing != null and crossing.on_deck(dir):
		_normal = dir
		global_transform = Transform3D(SphereMath.basis_from_up_fwd(dir, heading), crossing.ground(dir) + dir * hover)
		return
	if dir != _asked_dir or surface.height_fn != _asked_fn:
		_asked_dir = dir
		_asked_fn = surface.height_fn
		_asked_at = surface.ground(dir)
		_asked_n = surface.normal_at(dir, _asked_at)
	_normal = _asked_n if delta <= 0.0 else SphereMath.slerp_safe(_normal, _asked_n, SphereMath.damp(8.0, delta))
	var up_v: Vector3 = SphereMath.slerp_safe(dir, _normal, tilt)
	global_transform = Transform3D(SphereMath.basis_from_up_fwd(up_v, heading), _asked_at + dir * hover)


## Compact state for far-away simulation (SphereCrewSim) or saving.
func to_record() -> Dictionary:
	var wps: Array = []
	for w: Vector3 in path:
		wps.append(w)
	return {"dir": dir, "heading": heading, "goal": goal, "path": wps, "speed": speed,
		"cell": cell, "hub": hub_cell, "target": _target_cell, "working": working, "cleaned": cleaned}


func from_record(r: Dictionary) -> void:
	dir = r.get("dir", dir)
	heading = SphereMath.tangent_dir(r.get("heading", heading), dir)
	goal = r.get("goal", Vector3.ZERO)
	path.clear()
	for w: Vector3 in r.get("path", []):
		path.append(w)
	speed = r.get("speed", speed)
	cell = r.get("cell", cell)
	hub_cell = r.get("hub", hub_cell)
	_target_cell = r.get("target", -1)
	working = r.get("working", false)
	cleaned = r.get("cleaned", cleaned)
	_apply_transform(0.0)

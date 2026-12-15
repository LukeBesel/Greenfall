extends RefCounted
## [F040] Narrow passages for the real robot body. A SphereBot (planet/sphere/sphere_bot.gd)
## with a type's real turn rate and body is driven by its own step() through SphereSwarm
## obstacle discs, at a chosen frame time and speed, along waypoints that keep a chosen
## clearance from the walls, as SphereCrew's string-pulled routes do (PULL_CLEAR_M).
##
## Layouts (metres in the tangent plane, x across the wall, y along it):
##   corner   a wall on x = 0 from y = 0 downwards; the route goes round its end by a
##            waypoint `clear` metres past the end disc
##   gap      the same wall with an opening 2 x `clear` wide; the route goes through its middle
##            at a slant
## The crew's own waypoint rule is applied each frame as SphereCrew._think does (a waypoint is
## passed within PASS_M / PASS_TIGHT_M, or after 3 s of getting no closer), and its stall rule
## (STALL_S without half a metre of progress) ends a run as "trapped".
## Verdicts per run: "through" (the centre crossed the wall line outside the opening: it
## tunnelled), "scrape" (the body overlapped a disc, with the depth), "trapped" (no arrival in
## LIMIT_S), else "clean".

const LIMIT_S := 60.0
const WALL_R := 0.77      # SphereObstacles turns a 3 x 0.3 m wall into discs of this radius
const WALL_STEP := 1.5
const WALL_LEN := 15.0

var surface: SphereSurface
var frame: Dictionary
var parent: Node
## The crew's two pass distances, open to experiment (the game's values by default).
var pass_open_m: float = SphereCrew.PASS_M
var pass_tight_m: float = SphereCrew.PASS_TIGHT_M
## Where the corner route starts; it ends at the mirror point. (-9, -6) turns about 90 degrees
## round the wall's end, (-9, -2) about 50, (-4, -9) about 130.
var corner_from := Vector2(-9.0, -6.0)


func _init(p_parent: Node, radius_m: float) -> void:
	parent = p_parent
	surface = SphereSurface.new(radius_m)
	frame = BellfordRiver.frame(Vector3(0.3, 0.8, 0.52).normalized(), radius_m)


func at(x: float, y: float) -> Vector3:
	return BellfordRiver.to_dir(frame, Vector2(x, y))


func xy(d: Vector3) -> Vector2:
	return BellfordRiver.to_site(frame, d)


func layout(kind: String, clear: float, body: float) -> Dictionary:
	var discs: Array = []
	var y := 0.0
	while y >= -WALL_LEN:
		discs.append([at(0.0, y), WALL_R])
		y -= WALL_STEP
	if kind == "corner":
		# The waypoint is raised until both legs of the route leave `clear` metres between the
		# body and the end of the wall (the legs are slanted, so that is more than straight up).
		var start := corner_from
		var lo := WALL_R + clear + body
		var hi := lo * 3.0 + 2.0
		for i: int in 24:
			var mid := (lo + hi) * 0.5
			if _leg_m(start, Vector2(0.0, mid)) - WALL_R - body < clear:
				lo = mid
			else:
				hi = mid
		return {"discs": discs, "open_from": WALL_R, "open_to": INF,
			"start": at(start.x, start.y), "path": [at(0.0, hi), at(-start.x, start.y)]}
	var top := WALL_R * 2.0 + 2.0 * (clear + body)
	y = top
	while y <= top + WALL_LEN:
		discs.append([at(0.0, y), WALL_R])
		y += WALL_STEP
	var mid_y := top * 0.5
	return {"discs": discs, "open_from": WALL_R, "open_to": top - WALL_R,
		"start": at(-9.0, mid_y), "path": [at(0.0, mid_y), at(9.0, mid_y)]}


## Distance from the wall's end disc (the origin) to the leg a-b.
func _leg_m(a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf(-a.dot(ab) / ab.length_squared(), 0.0, 1.0)
	return (a + ab * t).length()


## One run. `clear` is the free space left between the body and the walls at the waypoint.
func run(type_id: String, speed: float, dt: float, kind: String, clear: float) -> Dictionary:
	var profile := SphereRobotKinds.profile(type_id)
	var body := float(profile["body"])
	var lay := layout(kind, clear, body)
	var swarm := SphereSwarm.new(surface)
	swarm.obstacles = lay.discs
	var bot := SphereBot.new()
	parent.add_child(bot)
	bot.set_process(false)
	var path: Array[Vector3] = []
	path.assign(lay.path)
	bot.setup(surface, lay.start, path[0] - lay.start)
	bot.turn_rate = float(profile["turn"])
	bot.body_radius = body
	bot.speed = speed
	bot.stop_m = 0.5
	swarm.add(bot)
	bot.go_via(path)
	var t := 0.0
	var worst := INF
	var through := false
	var prev := xy(bot.dir)
	var wp_best := INF
	var wp_t := 0.0
	var stall_best := INF
	var stall_t := 0.0
	while t < LIMIT_S and bot.has_goal():
		bot.step(dt)
		t += dt
		var p := xy(bot.dir)
		for o: Array in lay.discs:
			worst = minf(worst, bot.dir.angle_to(o[0]) * surface.radius - float(o[1]) - body)
		if (prev.x < 0.0) != (p.x < 0.0):
			var y := lerpf(prev.y, p.y, absf(prev.x) / maxf(absf(prev.x) + absf(p.x), 0.0001))
			if y < float(lay.open_from) or y > float(lay.open_to):
				through = true
		prev = p
		if not bot.has_goal():
			break
		# SphereCrew._think, the "go" branch.
		if not bot.path.is_empty():
			var wd := bot.dir.angle_to(bot.goal) * surface.radius
			if wd < wp_best - 0.3:
				wp_best = wd
				wp_t = 0.0
			else:
				wp_t += dt
			var tight := not swarm.obstacles_near(bot.goal, 2.5).is_empty()
			if wd < (pass_tight_m if tight else pass_open_m) or wp_t > 3.0:
				bot.goal = bot.path.pop_front()
				wp_best = INF
				wp_t = 0.0
		# SphereCrew._check_stall.
		var left := bot.distance_to_goal()
		if left < stall_best - 0.5:
			stall_best = left
			stall_t = 0.0
		else:
			stall_t += dt
			if stall_t >= SphereCrew.STALL_S:
				break
	var arrived := not bot.has_goal()
	swarm.remove(bot)
	bot.free()
	var verdict := "clean"
	if through:
		verdict = "through"
	elif not arrived:
		verdict = "trapped"
	elif worst < -0.02:
		verdict = "scrape"
	return {"verdict": verdict, "worst": worst, "time": t}


## The worst verdict over a grid of speeds and frame times, as one letter:
## "." clean, "s" scrape, "x" trapped, "T" through.
func worst(type_id: String, speeds: Array, dts: Array, kind: String, clear: float) -> String:
	var out := "."
	for speed: float in speeds:
		for dt: float in dts:
			var v: String = run(type_id, speed, dt, kind, clear).verdict
			if v == "through":
				return "T"
			if v == "trapped":
				out = "x"
			elif v == "scrape" and out == ".":
				out = "s"
	return out

extends GutTest
## [f033] Obstacle changes by difference and only the touched routes replanned
## (systems/fable/f033/obstacle_ledger.gd), on Verdance's real hex grid with real SphereBots
## driving FootprintRoute paths. docs/fable/F033.md has the numbers.

const Ledger := preload("res://systems/fable/f033/obstacle_ledger.gd")
const FootprintRoute := preload("res://systems/fable/f031/footprint_route.gd")

var _grid: SphereGrid
var _hub: Vector3
var _plane: FootprintRoute  # only for plane <-> dir


func before_all() -> void:
	_grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	_hub = _grid.centers[_grid.cell_count() / 3]
	_plane = FootprintRoute.new(_hub, _grid.radius_m)


func _at(x: float, y: float) -> Vector3:
	return _plane.to_dir(Vector2(x, y))


## A town's worth of circles round the hub (the start site has 1,960), none within `keep_m` of it.
func _town(rng: RandomNumberGenerator, n: int, spread_m: float, keep_m: float) -> Array:
	var out: Array = []
	while out.size() < n:
		var p := Vector2(rng.randf_range(-spread_m, spread_m), rng.randf_range(-spread_m, spread_m))
		if p.length() > keep_m:
			out.append([_plane.to_dir(p), rng.randf_range(0.3, 2.4)])
	return out


func _reference(groups: Dictionary) -> Dictionary:
	var all: Array = []
	for k: Variant in groups:
		all.append_array(groups[k])
	var out: Dictionary = {}
	for c: int in SphereObstacles.blocked_cells(_grid, all, -2.0):
		out[c] = true
	return out


func test_blocked_cells_by_difference_equal_a_full_rebuild() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var ledger := Ledger.new(_grid)
	var groups: Dictionary = {"site0": _town(rng, 1900, 260.0, 0.0)}
	ledger.set_group("site0", groups["site0"])
	var mirror: Dictionary = _reference(groups)
	assert_eq(ledger.blocked.size(), mirror.size(), "the town alone")
	var full_us: int = 0
	var diff_us: int = 0
	var wrong: int = 0
	for i: int in 120:
		var key: String = ["home", "fabricator", "rocket", "site0", "faryard1"][rng.randi() % 5]
		var list: Array = (groups.get(key, []) as Array).duplicate()
		match rng.randi() % 4:
			0, 1:  # a machine goes up
				for k: int in 1 + rng.randi() % 4:
					list.append([_at(rng.randf_range(-60, 60), rng.randf_range(-60, 60)), rng.randf_range(1.0, 4.5)])
			2:  # one comes down
				if not list.is_empty():
					list.remove_at(rng.randi() % list.size())
			3:  # a group is measured again and nothing differs
				pass
		groups[key] = list
		var t0: int = Time.get_ticks_usec()
		var ch: Dictionary = ledger.set_group(key, list)
		diff_us += Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		var ref: Dictionary = _reference(groups)
		full_us += Time.get_ticks_usec() - t0
		for c: int in ch["cells_added"]:
			mirror[c] = true
		for c: int in ch["cells_removed"]:
			mirror.erase(c)
		if ledger.blocked.size() != ref.size() or mirror.size() != ref.size():
			wrong += 1
			continue
		for c: int in ref:
			if not ledger.blocked.has(c) or not mirror.has(c):
				wrong += 1
				break
	assert_eq(wrong, 0, "120 edits: the kept set and the reported flips both equal a rebuild from every circle")
	gut.p("120 edits with a 1,900-circle town loaded: full rebuild %.1f ms an edit, by difference %.2f ms an edit" % [full_us / 120000.0, diff_us / 120000.0])
	assert_lt(diff_us * 5, full_us, "at least five times cheaper (an edit inside the 1,900-circle group still keys every circle)")


func test_the_same_list_again_changes_nothing() -> void:
	var ledger := Ledger.new(_grid)
	var list: Array = [[_at(4, 0), 2.0], [_at(9, 3), 1.5]]
	assert_true(ledger.set_group("home", list)["changed"])
	var v: int = ledger.version
	var again: Dictionary = ledger.set_group("home", list.duplicate(true))
	assert_false(again["changed"], "SliceOrbit measures the home machines again on every visibility change")
	assert_eq(ledger.version, v)
	assert_eq((again["touched"] as Array).size(), 0)
	ledger.set_group("home", [])
	assert_eq(ledger.blocked.size(), 0, "removed: nothing stays blocked")


func test_only_routes_that_cut_the_new_machine_are_touched() -> void:
	var ledger := Ledger.new(_grid)
	ledger.set_group("site0", [[_at(0, 40), 2.0]])
	ledger.hold("through", _at(-20, 0), [_at(20, 0)], 0.45)
	ledger.hold("beside", _at(-20, 4), [_at(20, 4)], 0.45)
	ledger.hold("far", _at(-20, 90), [_at(20, 90)], 0.45)
	ledger.hold("behind", _at(6, 0), [_at(20, 0)], 0.45)  # already past the spot
	var ch: Dictionary = ledger.set_group("home", [[_at(0, 0.3), 1.75]])
	assert_eq(ch["touched"], ["through"], "one of four")
	assert_almost_eq(ledger.metres_to_impact("through"), 20.0 - sqrt(pow(1.75 + 0.45 + Ledger.TOUCH_M, 2.0) - 0.09), 0.1, "and where along its drive")
	assert_eq(ledger.waiting(), ["through"])
	assert_false(ledger.must_wait("through", _at(-20, 0), 2.0), "17 m short of the wall: keep driving until its turn")
	assert_true(ledger.must_wait("through", _at(-3.5, 0), 2.0), "1.3 m short and still not replanned: wait")
	assert_false(ledger.must_wait("beside", _at(-2, 4), 2.0))
	var seen: Array = []
	assert_eq(ledger.drain(4, func(id: Variant) -> void:
		seen.append(id)
		ledger.hold(id, _at(-20, 0), [_at(0, 4), _at(20, 0)], 0.45)), 0)
	assert_eq(seen, ["through"])
	assert_false(ledger.must_wait("through", _at(-3.5, 0), 2.0), "replanned: free to go")
	# The machine comes down: the bent route can be straightened, the straight ones cannot improve.
	var gone: Dictionary = ledger.set_group("home", [])
	assert_eq(gone["touched"], [])
	assert_eq(gone["improvable"], ["through"])
	ledger.advance("through", _at(1, 4), 1)
	ledger.release("far")
	assert_eq(ledger.held(), 3)


## 24 real bots driving, 12 machines dropped on their roads in six seconds.
## strategy: "none" (as the game is), "all" (every robot replans on every change), "ledger".
func _rush(strategy: String, seed_n: int = 3303) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var surface := SphereSurface.new(_grid.radius_m)
	var town: Array = _town(rng, 500, 70.0, 5.0)
	var planner := FootprintRoute.new(_hub, _grid.radius_m)
	planner.set_circles("site0", town)
	var ledger := Ledger.new(_grid)
	ledger.set_group("site0", town)
	var sw := SphereSwarm.new(surface)
	sw.obstacles = ledger.circles_near(_hub, 500.0)
	var bots: Array[SphereBot] = []
	var goals: Array[Vector3] = []
	var body: float = 0.45
	var look: float = maxf(1.5, SphereRobotKinds.speed("haulbug", 0) * 0.5)
	var out: Dictionary = {"replans": 0, "plan_ms": 0.0, "worst_tick_ms": 0.0, "crossings": 0, "clips": 0, "arrived": 0, "waits": 0, "bots": 0, "machines": 0}
	var tries: int = 0
	while bots.size() < 24 and tries < 400:
		tries += 1
		var a := Vector2(rng.randf_range(-55, 55), rng.randf_range(-55, 55))
		var b := Vector2(rng.randf_range(-55, 55), rng.randf_range(-55, 55))
		if a.distance_to(b) < 45.0 or planner.clearance(a, 3.0) < 1.5 or planner.clearance(b, 3.0) < 1.5:
			continue
		var plan: Dictionary = planner.drive(planner.to_dir(a), planner.to_dir(b), body, look)
		if not bool(plan["ok"]) or bool(plan["tight"]):
			continue
		var bot: SphereBot = autofree(SphereBot.new())
		bot.setup(surface, planner.to_dir(a), SphereMath.heading_to(planner.to_dir(a), plan["path"][0], Vector3.ZERO))
		SphereRobotKinds.apply(bot, "haulbug", 0)
		bot.go_via(plan["path"])
		ledger.hold(bots.size(), bot.dir, plan["path"], body)
		bots.append(bot)
		goals.append(planner.to_dir(b))
	out["bots"] = bots.size()
	var machines: Array = []
	var inside: Dictionary = {}
	var next_build: float = 0.5
	var t: float = 0.0
	var replan: Callable = func(id: Variant) -> void:
		var bot: SphereBot = bots[id]
		var t0: int = Time.get_ticks_usec()
		var plan: Dictionary = planner.drive(bot.dir, goals[id], body, look)
		out["plan_ms"] = float(out["plan_ms"]) + float(Time.get_ticks_usec() - t0) / 1000.0
		out["replans"] = int(out["replans"]) + 1
		if bool(plan["ok"]):
			bot.go_via(plan["path"])
			ledger.hold(id, bot.dir, plan["path"], body)
		else:
			bot.goal = Vector3.ZERO
			bot.path.clear()
			ledger.release(id)
	var driving: int = bots.size()
	while t < 90.0 and (driving > 0 or t < 8.0):
		driving = 0
		var tick0: int = Time.get_ticks_usec()
		t += 1.0 / 60.0
		if machines.size() < 12 and t >= next_build:
			next_build += 0.5
			# On the road of a robot still driving, 6 to 14 m ahead of it, clear of every body.
			for k: int in bots.size():
				var bot: SphereBot = bots[(k + machines.size() * 5) % bots.size()]
				if not bot.has_goal() or bot.distance_to_goal() < 20.0:
					continue
				var ahead: Vector3 = bot.goal if bot.path.is_empty() else bot.path[mini(bot.path.size() - 1, 12)]
				var spot: Vector3 = bot.dir.slerp(ahead, clampf(10.0 / maxf(bot.dir.angle_to(ahead) * surface.radius, 10.0), 0.0, 1.0)).normalized()
				var free: bool = true
				for o: SphereBot in bots:
					if o.dir.angle_to(spot) * surface.radius < 5.0:
						free = false
				for g: Vector3 in goals:
					if g.angle_to(spot) * surface.radius < 5.0:
						free = false
				if not free:
					continue
				machines.append([spot, 1.75])
				planner.set_circles("home", machines)
				var ch: Dictionary = ledger.set_group("home", machines.duplicate())
				sw.obstacles = ledger.circles_near(_hub, 500.0)
				if strategy == "all":
					for id: int in bots.size():
						if bots[id].has_goal():
							replan.call(id)
				elif strategy == "none":
					ledger.drain(99, func(_id: Variant) -> void: pass)
				assert_true(ch["changed"])
				break
		if strategy == "ledger":
			ledger.drain(2, replan)
		for id: int in bots.size():
			var bot: SphereBot = bots[id]
			if not bot.has_goal():
				continue
			if strategy == "ledger" and ledger.must_wait(id, bot.dir, 2.5):
				out["waits"] = int(out["waits"]) + 1
				driving += 1
				continue
			bot.step(1.0 / 60.0)
			driving += 1 if bot.has_goal() else 0
			ledger.advance(id, bot.dir, bot.path.size() + 1)
			for m: int in machines.size():
				var clear: float = bot.dir.angle_to(machines[m][0]) * surface.radius - float(machines[m][1])
				var key: String = "%d:%d" % [id, m]
				if clear < 0.0 and not inside.has(key):
					inside[key] = true
					out["crossings"] = int(out["crossings"]) + 1
				if clear < body and not inside.has("c" + key):
					inside["c" + key] = true
					out["clips"] = int(out["clips"]) + 1
		out["worst_tick_ms"] = maxf(float(out["worst_tick_ms"]), float(Time.get_ticks_usec() - tick0) / 1000.0)
	for id: int in bots.size():
		var bot: SphereBot = bots[id]
		out["arrived"] = int(out["arrived"]) + (0 if bot.has_goal() else 1)
		if bot.has_goal():
			var nearest: float = INF
			for m: Array in machines:
				nearest = minf(nearest, bot.dir.angle_to(m[0]) * surface.radius - float(m[1]))
			var others: float = INF
			for o: SphereBot in bots:
				if o != bot:
					others = minf(others, o.dir.angle_to(bot.dir) * surface.radius)
			gut.p("  still driving: bot %d, %.1f m to go, %d waypoints, speed %.2f, waiting %s, town clear %.2f, machine clear %.2f, nearest bot %.2f m, goal clear %.2f" % [id, bot.distance_to_goal(), bot.path.size(), bot.moving_speed, ledger.waiting().has(id), planner.clearance(planner.to_plane(bot.dir), 5.0), nearest, others, planner.clearance(planner.to_plane(goals[id]), 5.0)])
	out["machines"] = machines.size()
	return out


func test_rapid_construction_replans_only_the_touched_and_none_drive_through() -> void:
	var none: Dictionary = _rush("none")
	var all: Dictionary = _rush("all")
	var led: Dictionary = _rush("ledger")
	for row: Array in [["no invalidation (today)", none], ["replan everyone on every change", all], ["ledger, 2 replans a tick", led]]:
		var r: Dictionary = row[1]
		gut.p("%s: %d bots, %d machines; drove into a new machine %d times (body clips %d), replans %d (%.0f ms planning, worst tick %.1f ms), waits %d ticks, arrived %d" % [
			row[0], r["bots"], r["machines"], r["crossings"], r["clips"], r["replans"], r["plan_ms"], r["worst_tick_ms"], r["waits"], r["arrived"]])
	assert_eq(int(none["bots"]), 24)
	assert_eq(int(none["machines"]), 12)
	assert_gt(int(none["crossings"]), 0, "without invalidation robots drive into machines built on their road")
	assert_eq(int(led["crossings"]), 0, "with the ledger none does")
	var second: Dictionary = _rush("ledger", 77)
	gut.p("ledger, a second layout: %d bots, %d machines, drove into a new machine %d times, replans %d, arrived %d" % [second["bots"], second["machines"], second["crossings"], second["replans"], second["arrived"]])
	assert_eq(int(second["crossings"]), 0, "nor on a second layout")
	assert_eq(int(second["arrived"]), int(second["bots"]))
	assert_lt(int(led["replans"]) * 4, int(all["replans"]), "for under a quarter of the replans")
	assert_lt(float(led["plan_ms"]) * 3.0, float(all["plan_ms"]), "and under a third of the planning time")
	assert_eq(int(led["arrived"]), 24, "and every robot still arrives")

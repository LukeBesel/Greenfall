extends GutTest
## [F158] A detour search runs on a worker thread from a private snapshot. While it is out the
## asking robot can be removed (a load replaces every robot), unloaded, given another job, sped
## up by a purchase, or have other buildings come into range. Whatever comes back must never
## steer a robot it was not computed for, or the right robot under conditions it did not see.
##
## Both planners run every case against the real SphereCrew: "base" is robots/sphere/yard_drive.gd
## as shipped, "guard" is systems/fable/f158/detour_guard.gd. A case where the shipped planner
## still steers on a stale answer is reported as reproduced (pending line), never as a failure
## of this suite: the guard is the thing under test.

const Base := preload("res://robots/sphere/yard_drive.gd")
const Guard := preload("res://systems/fable/f158/detour_guard.gd")
const Planner := preload("res://robots/sphere/footprint_route.gd")
const Stress := preload("res://tools/fable/f158/detour_stress.gd")

var _g5: SphereGrid
var _t5: SphereTerrain


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func _rig(planner: String) -> Stress.Rig:
	var rig := Stress.Rig.new(_g5, _t5, planner == "guard")
	add_child_autofree(rig.crew)
	rig.ready()
	return rig


func _reproduced(planner: String, steered: bool, what: String) -> void:
	if planner == "guard":
		assert_false(steered, what)
	elif steered:
		pending("reproduced on the shipped planner: " + what)
	else:
		pass_test("the shipped planner no longer does this: " + what)


func test_instance_ids_are_not_handed_out_again() -> void:
	# The owner of a search is remembered by instance id. A removed robot's id must not come
	# back on its replacement.
	var seen := {}
	var again := 0
	for i: int in 20000:
		var n := Node3D.new()
		if seen.has(n.get_instance_id()):
			again += 1
		seen[n.get_instance_id()] = true
		n.free()
	assert_eq(again, 0)


func test_a_replacement_is_never_steered_by_the_old_search(planner: String = use_parameters(["base", "guard"])) -> void:
	for how: String in ["continue", "removed", "demote_promote"]:
		var rig := _rig(planner)
		var old := rig.ask("haulbug")
		var old_id := old.get_instance_id()
		var end := old.goal
		var start := old.dir
		var fresh: SphereBot
		match how:
			"continue":
				rig.crew.from_dict(rig.crew.to_dict())  # what Continue does: every robot is made again
				fresh = rig.body(rig.crew.units[0])
			"removed":
				var unit: Dictionary = rig.crew.units[0]
				rig.crew._demote(unit)
				rig.crew.units.erase(unit)
				fresh = rig.body(rig.crew.spawn("haulbug", 0, 100))
			"demote_promote":
				rig.crew._demote(rig.crew.units[0])
				fresh = rig.body(rig.crew.units[0])
		# The replacement stands where the old one stood and wants the same place.
		fresh.set_process(false)
		fresh.dir = start
		fresh.go_via([end])
		rig.crew.units[0].mode = "go"
		assert_ne(fresh.get_instance_id(), old_id, how)
		await rig.finish(self)
		assert_true(fresh.path.is_empty(), "%s %s: the old answer steered the replacement" % [planner, how])
		assert_eq(fresh.goal, end, how)
		rig.close()


func test_the_same_body_under_another_record_is_a_replacement(planner: String = use_parameters(["base", "guard"])) -> void:
	# Not something the crew does today (a record and its body are made together). It is the
	# cheapest future mistake: reuse a body for the next hire. The id alone cannot tell.
	var rig := _rig(planner)
	var bot := rig.ask("haulbug")
	var old: Dictionary = rig.crew.units[0]
	var hire: Dictionary = old.duplicate(true)
	hire.name = "Replacement"
	hire.bot = bot
	old.bot = null
	rig.crew.units[0] = hire
	await rig.finish(self)
	_reproduced(planner, not bot.path.is_empty(), "the old worker's answer steered the worker hired into its body")
	rig.close()


func test_unloading_or_a_new_job_drops_the_answer_unless_the_trip_is_the_same(planner: String = use_parameters(["base", "guard"])) -> void:
	for how: String in ["unloaded", "other_place", "same_place"]:
		var rig := _rig(planner)
		var bot := rig.ask("haulbug", "to_depot")
		var unit: Dictionary = rig.crew.units[0]
		var end := bot.goal
		match how:
			"unloaded":
				rig.crew._drop_job(unit)  # the real release: claim, bale and route all go
			"other_place":
				rig.crew._drop_job(unit)
				bot.go_via([_g5.centers[300]])
				unit.mode = "to_bale"
			"same_place":
				rig.crew._drop_job(unit)
				bot.go_via([end])
				unit.mode = "to_bale"
		var goal := bot.goal
		await rig.finish(self)
		if how == "same_place":
			# Same robot, same spot, same destination, same buildings: the answer is still true.
			assert_false(bot.path.is_empty(), planner)
			assert_eq(bot.path.back(), end, planner)
			assert_gte(rig.room(bot), rig.need(bot) - Stress.TOLERANCE_M, planner)
		else:
			assert_true(bot.path.is_empty(), "%s %s" % [planner, how])
			assert_eq(bot.goal, goal, "%s %s" % [planner, how])
		rig.close()


func test_a_speed_purchase_mid_search_does_not_leave_a_route_with_too_little_room(planner: String = use_parameters(["base", "guard"])) -> void:
	var rig := _rig(planner)
	var bot := rig.ask("haulbug")
	var slow_need := rig.need(bot)
	assert_true(rig.faster(rig.crew.units[0]), "a faster tier exists")
	var fast_need := rig.need(bot)
	assert_gt(fast_need, slow_need + 0.3)
	await rig.finish(self)
	var steered := not bot.path.is_empty()
	var short := steered and rig.room(bot) < fast_need - Stress.TOLERANCE_M
	gut.p("[F158] %s speed: steered %s, route room %.2f m, needs %.2f m (asked at %.2f m)" % [planner, steered, rig.room(bot) if steered else NAN, fast_need, slow_need])
	_reproduced(planner, short, "a route sized for the slower robot steered the faster one")
	if planner == "guard":
		assert_eq(rig.drive.last_outcome, "speed")
		# It asks again at once and the second answer fits the faster robot (or there is none).
		rig.crew._yard_drive.update(rig.crew)
		assert_gte(rig.drive._task, 0, "asked again")
		await rig.finish(self)
		if not bot.path.is_empty():
			assert_gte(rig.room(bot), fast_need - Stress.TOLERANCE_M)
	# What the body then does on the route it was given, driven by the real motor at 60 Hz.
	var gap := INF
	for frame: int in 1800:
		if not bot.has_goal():
			break
		rig.crew._think(rig.crew.units[0], 1.0 / 60.0)
		bot.step(1.0 / 60.0)
		gap = minf(gap, bot.dir.angle_to(rig.crew.swarm.obstacles[0][0]) * rig.crew.surface.radius - 1.3 - bot.body_radius)
	gut.p("[F158] %s speed: closest the hull came to the machine %.2f m at %.1f m/s" % [planner, gap, bot.speed])
	assert_gt(gap, 0.0, planner + ": the hull must not touch the machine")
	rig.close()


func test_buildings_that_come_into_range_mid_search_drop_the_answer(planner: String = use_parameters(["base", "guard"])) -> void:
	var rig := _rig(planner)
	var bot := rig.ask_between_groups()
	rig.walk_focus_into_range()
	assert_gt(rig.crew.swarm.obstacles.size(), 1, "the second group joined the list")
	await rig.finish(self)
	var steered := not bot.path.is_empty()
	var short := steered and rig.room(bot) < rig.need(bot) - Stress.TOLERANCE_M
	gut.p("[F158] %s range: steered %s, route room %.2f m, needs %.2f m" % [planner, steered, rig.room(bot) if steered else NAN, rig.need(bot)])
	_reproduced(planner, short, "a route planned without a building steered the robot once the building was in range")
	if planner == "guard":
		assert_eq(rig.drive.last_outcome, "obstacles")
	rig.close()


func test_a_robot_that_moved_on_gets_to_ask_again_a_bounded_number_of_times(planner: String = use_parameters(["base", "guard"])) -> void:
	var rig := _rig(planner)
	var bot := rig.ask("haulbug")
	var asks := 1
	for round: int in 8:
		bot.dir = SphereMath.advance(bot.dir, bot.heading, 1.0 / rig.crew.surface.radius)[0]  # a metre on
		await rig.finish(self)
		assert_true(bot.path.is_empty(), "%s round %d" % [planner, round])
		rig.crew._yard_drive.update(rig.crew)
		if rig.drive._task < 0:
			break
		asks += 1
	gut.p("[F158] %s moved: %d searches for one destination" % [planner, asks])
	if planner == "guard":
		assert_eq(asks, Guard.ASKS_PER_DESTINATION)
	elif asks == 1:
		pending("reproduced on the shipped planner: one late answer and the robot never gets a detour for that trip")
	rig.close()


func test_tables_do_not_grow_with_every_load() -> void:
	var rig := _rig("guard")
	for i: int in 40:
		rig.ask("haulbug")
		await rig.finish(self)
		rig.crew.from_dict(rig.crew.to_dict())
		rig.body(rig.crew.units[0])
		rig.crew.units.resize(1)
	rig.crew._yard_drive.update(rig.crew)
	assert_lte(rig.drive._checked.size(), 4)
	assert_lte(rig.drive._asks.size(), 4)
	rig.close()


func test_seeded_interruptions_never_leave_a_stale_route(planner: String = use_parameters(["base", "guard"])) -> void:
	var tally := {"episodes": 0, "applied": 0, "wrong_robot": 0, "wrong_place": 0, "short_room": 0, "worst_short_m": 0.0, "by": {}}
	for seed_n: int in 240:
		var rig := _rig(planner)
		await Stress.episode(rig, seed_n, tally, self)
		rig.close()
	gut.p("[F158] %s stress: %s" % [planner, JSON.stringify(tally)])
	var bad: int = tally.wrong_robot + tally.wrong_place + tally.short_room
	if planner == "guard":
		assert_eq(bad, 0, JSON.stringify(tally))
		assert_gt(tally.applied, 40, "the guard still lets true answers through")
	elif bad > 0:
		pending("reproduced on the shipped planner: %d stale routes in %d episodes" % [bad, tally.episodes])
	else:
		pass_test("no stale route on the shipped planner")

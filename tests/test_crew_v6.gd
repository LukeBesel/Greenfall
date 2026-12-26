extends GutTest
## [v6crew] Robots as the heart of the mid-game: the hello, sensible defaults without the Command
## view, one robot one hub, readable states and reasons, hub readouts and the away note.

var _g: SphereGrid
var _t: SphereTerrain


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func _world(junk: bool = true) -> Dictionary:
	var cells := SphereCells.new(_g.cell_count())
	if not junk:
		cells.junk.fill(0.0)
		cells.state.fill(1)
		cells.refresh_all()
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[100])
	crew.focus = lumi
	return {"cells": cells, "surface": surface, "crew": crew, "lumi": lumi}


func _run(crew: SphereCrew, seconds: float, dt: float = 0.1) -> void:
	for i: int in int(seconds / dt):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)


## A hub far from hub 100 on the level-5 grid (regions do not overlap).
func _far_hub() -> int:
	var best: int = 0
	var bd: float = 0.0
	for c: int in range(0, _g.cell_count(), 37):
		var d: float = _g.distance_m(100, c)
		if d > bd:
			bd = d
			best = c
	return best


func test_a_new_robot_says_hello_then_starts_on_the_nearest_dirty_hex_by_itself() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var u: Dictionary = crew.spawn("scoopie", 0, 100)
	crew.greet(u)
	assert_eq(str(u["mode"]), "hello")
	assert_eq(CrewTalk.state(crew, u), CrewTalk.HELLO)
	var from: Vector3 = crew.unit_dir(u)
	_run(crew, 1.5)
	assert_eq(str(u["mode"]), "hello", "still looking around after 1.5 s")
	assert_gt(from.angle_to(crew.unit_dir(u)) * crew.surface.radius, 1.0, "it rolled out of the bay")
	var h0: Vector3 = (u["bot"] as SphereBot).heading
	_run(crew, 0.8)
	assert_gt(h0.angle_to((u["bot"] as SphereBot).heading), 0.2, "it looks around")
	_run(crew, SphereCrew.HELLO_S)
	assert_true(str(u["mode"]) in ["go", "work"], "then it works with no zone painted (mode %s)" % u["mode"])
	assert_true(crew.zones.is_empty())
	assert_lt(_g.distance_m(int(u["job"]), 100), 40.0, "on a dirty hex right by the base")


class NearbyPilot extends Patch:
	func _ready() -> void:
		pass


func test_worker_status_waits_for_lumi_to_stop_scooping_beside_the_robot() -> void:
	var orbit := OrbitCrews.new()
	add_child_autofree(orbit)
	orbit.crew = _world().crew
	var worker := orbit.crew.spawn("scoopie", 0, 100)
	orbit.crew.greet(worker)
	var pilot := NearbyPilot.new()
	pilot.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(pilot)
	pilot.global_position = worker.bot.global_position
	pilot._idle_time = 0.1
	assert_eq(orbit.robot_prompt(pilot), "", "walking past")
	pilot._idle_time = 0.4
	pilot._scoop_busy = 0.2
	assert_eq(orbit.robot_prompt(pilot), "", "finishing a scoop")
	pilot._scoop_busy = 0.0
	assert_string_contains(orbit.robot_prompt(pilot), worker.name)
	pilot.global_position += Vector3.RIGHT * (OrbitCrews.LOOK_M + 1.0)
	assert_eq(orbit.robot_prompt(pilot), "", "outside the worker's range")


func test_robots_take_near_work_first_and_never_idle_while_work_is_in_reach() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	for i: int in 3:
		crew.spawn("scoopie", 0, _g.cells_around(100, 1)[i + 1])
	_run(crew, 240.0, 0.2)
	for u: Dictionary in crew.robots():
		assert_lt(float(u["log"]["idle_s"]), 6.0, "%s idled %.1f s with a dirty region around it" % [u["name"], float(u["log"]["idle_s"])])
		assert_lt(_g.distance_m(crew.unit_cell(u), 100), 80.0, "%s stays near the base" % u["name"])


func test_a_robot_belongs_to_the_hub_it_is_built_at() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var far: int = _far_hub()
	crew.hubs = PackedInt32Array([100, far])
	assert_eq(crew.nearest_hub(_g.centers[_g.cells_around(far, 2)[7]]), far)
	assert_eq(crew.nearest_hub(_g.centers[100]), 100)
	var a: Dictionary = crew.spawn("scoopie", 0, 100, 100)
	var b: Dictionary = crew.spawn("scoopie", 0, far, far)
	var hb: Dictionary = crew.spawn("haulbug", 0, far, far)
	var sold: Dictionary = {}
	crew.hub_bale_cashed.connect(func(hub: int, amount: float) -> void:
		sold[hub] = float(sold.get(hub, 0.0)) + amount)
	crew.run_far(600.0, 0.5)
	_run(crew, 5.0)
	assert_lt(_g.distance_m(crew.unit_cell(b), far), crew.region_m(), "the far hub's robot stays and cleans around its hub")
	assert_lt(_g.distance_m(crew.unit_cell(hb), far), crew.region_m(), "its hauler too")
	assert_lt(_g.distance_m(crew.unit_cell(a), 100), crew.region_m())
	assert_gt(float(b["log"]["junk"]), 50.0, "and works while Lumi is at the other hub")
	assert_gt(float(hb["log"]["hauled"]), 0.0, "bales are cashed at the far hub, not carried across the planet")
	assert_gt(float(crew.hub_log[far]["cubes"]), 0.0)
	assert_eq(float(sold.get(far, 0.0)), float(crew.hub_log[far]["cubes"]))
	assert_false(sold.has(100), "the home crew has no hauler")


func test_haulers_leave_another_hubs_bales_alone() -> void:
	var w: Dictionary = _world(false)
	var crew: SphereCrew = w["crew"]
	var far: int = _far_hub()
	crew.hubs = PackedInt32Array([100, far])
	crew.bales.append({"id": 1, "cell": far, "dir": _g.centers[far], "value": 5.0, "units": 10.0, "claimed": ""})
	var hb: Dictionary = crew.spawn("haulbug", 0, 100, 100)
	_run(crew, 3.0)
	assert_eq(str(hb["mode"]), "idle")
	assert_eq(str(hb["idle"]), "no bales")
	assert_eq(crew.bales_waiting(100), 0)
	assert_eq(crew.bales_waiting(far), 1)
	crew.bales[0]["claimed"] = "Haul Bug"
	assert_eq(crew.bales_waiting(far), 0, "a Haul Bug is already collecting this bale")
	crew.bales[0]["claimed"] = ""
	assert_eq(crew.bales_waiting(far), 1, "an abandoned job counts again")


func test_a_zone_belongs_to_the_hub_it_is_painted_at() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var far: int = _far_hub()
	crew.hubs = PackedInt32Array([100, far])
	var zc: int = _g.cells_around(100, 2)[9]
	crew.set_zone_cell("clean", zc, true)
	assert_eq(crew.claim_dirty(100, 100, -1, "clean", "a"), zc, "the home crew cleans the painted hex first")
	var fc: int = crew.claim_dirty(far, far, -1, "clean", "b")
	assert_lt(_g.distance_m(fc, far), crew.region_m(), "the other hub's crew carries on around its own hub")


func test_every_state_has_a_short_line_and_a_reason() -> void:
	var w: Dictionary = _world(false)
	var crew: SphereCrew = w["crew"]
	var sc: Dictionary = crew.spawn("scoopie", 0, 100)
	var hb: Dictionary = crew.spawn("haulbug", 0, 100)
	_run(crew, 3.0)
	assert_eq(CrewTalk.line(crew, sc), tr("No dirty ground left around this base."))
	assert_eq(CrewTalk.line(crew, hb), tr("No bales to carry right now."))
	assert_eq(CrewTalk.state(crew, sc), CrewTalk.IDLE)
	assert_true(CrewTalk.look_text(crew, sc).contains(str(sc["name"])))
	for why: String in ["zone clean", "zone done", "no bales", "nothing to plant", "out of seeds", "nothing to water", "no water", "no lake junk", "no path"]:
		assert_true(CrewTalk.IDLE_LINE.has(why), "idle reason '%s' has a line" % why)
		assert_lt(str(CrewTalk.IDLE_LINE[why]).length(), 50, "and it is short")
	for st: int in [CrewTalk.WORK, CrewTalk.MOVE, CrewTalk.CARRY, CrewTalk.IDLE, CrewTalk.HELP, CrewTalk.HELLO]:
		assert_eq(BotBadge.look(st, "clean").size(), 2)
	assert_eq(str(BotBadge.look(CrewTalk.HELP, "clean")[1]), "!")
	assert_ne(BotBadge.look(CrewTalk.WORK, "clean")[0], BotBadge.look(CrewTalk.WORK, "haul")[0], "jobs differ by colour")


func test_scoopies_ask_for_a_haul_bug_when_bales_pile_up() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var sc: Dictionary = crew.spawn("scoopie", 0, 100)
	for i: int in CrewTalk.PILE_NO_HAULER:
		crew.bales.append({"id": 100 + i, "cell": 100, "dir": _g.centers[100], "value": 5.0, "units": 10.0, "claimed": ""})
	var fl: Dictionary = GameState.flags.duplicate(true)
	GameState.flags["research"] = {"done": []}  # [v8bot] no Haul Bug plans yet: no nag, the Scoopie just works
	_run(crew, 12.0)
	assert_false(CrewTalk.needs_hauler(crew, 100), "no Haul Bug plans yet: nothing to ask for")
	assert_ne(CrewTalk.line(crew, sc), tr("Bales are piling up. Build a Haul Bug."))
	var req: String = Research.robot_requirement("haulbug")
	GameState.flags["research"] = {"done": [req] if req != "" else []}
	_run(crew, 1.5)
	assert_true(CrewTalk.needs_hauler(crew, 100))
	assert_eq(CrewTalk.line(crew, sc), tr("Bales are piling up. Build a Haul Bug."))
	assert_true(bool(CrewTalk.hub_summary(crew, 100)["needs_hauler"]))
	crew.spawn("haulbug", 0, 100)
	_run(crew, 2.0)
	assert_false(CrewTalk.needs_hauler(crew, 100), "one Haul Bug is enough for a small pile")
	# [v10guide] Critic 20: with a Haul Bug already there the line never says "Build a Haul Bug".
	assert_eq(CrewTalk.pile_line(crew, 100), tr("Bales are piling up. One more Haul Bug would help."))
	assert_eq(CrewTalk.pile_line(crew, 101), tr("Bales are piling up. Build a Haul Bug."))
	for i: int in CrewTalk.PILE_NO_HAULER + CrewTalk.PILE_PER_HAULER:
		crew.bales.append({"id": 1000 + i, "cell": 100, "claimed": ""})
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.crew = crew
	cmd.surface = w["surface"]
	var lines: Array = CommandOverlay.card_lines(cmd).map(func(row: Dictionary) -> String: return str(row["text"]))
	assert_has(lines, CrewTalk.pile_line(crew, 100), "the command card acknowledges the existing Haul Bug")
	GameState.flags = fl


func test_haul_bug_build_message_does_not_promise_cleaning() -> void:
	var w := _world()
	var fleet := SphereFleet.new()
	fleet.crew = w["crew"]
	add_child_autofree(fleet)
	var old_flags := GameState.flags.duplicate(true)
	var old_stats := GameState.stats.duplicate(true)
	var old_funds := GameState.currencies
	GameState.flags["research"] = {"done": [Research.robot_requirement("haulbug")]}
	GameState.currencies = {"cubes": fleet.build_cost("haulbug"), "parts": fleet.build_parts("haulbug")}
	var messages: Array[String] = []
	var on_toast := func(text: String, _kind: String) -> void: messages.append(text)
	EventBus.toast.connect(on_toast)
	var robot := fleet.build("haulbug", Vector3.ZERO)
	EventBus.toast.disconnect(on_toast)
	assert_not_null(robot)
	if robot:
		var label := tr(str(Economy.robots["haulbug"]["name"])) + " " + robot.robot_name
		assert_has(messages, tr("%s built.") % label)
	# SphereFleet returns a stand-in queued for deletion after this frame.
	await get_tree().process_frame
	GameState.flags = old_flags
	GameState.stats = old_stats
	GameState.currencies = old_funds


class RolloutYard extends Node3D:
	var launching := false
	var fleet: SphereFleet
	var _ruin_bits := {}


func _home_crew(yard: Node3D, crew: SphereCrew) -> SliceOrbit:
	var so := SliceOrbit.new()
	yard.add_child(so)
	so.w = yard
	so.crews = OrbitCrews.new()
	so.add_child(so.crews)
	so.crews.crew = crew
	so._queue_home_obstacles()
	return so


func test_landing_yard_obstacles_follow_built_machines_and_leave_the_scale_clear() -> void:
	var old := [GameState.flags, GameState.world]
	GameState.flags = {}
	GameState.world = {}
	var crew: SphereCrew = _world().crew
	var yard := RolloutYard.new()
	add_child_autofree(yard)
	yard.global_transform = Transform3D(SphereGrid.frame(_g.centers[100]), crew.focus.global_position)
	var anchors := VerdanceSite.START_YARD_ANCHORS
	var pod := Node3D.new()
	yard.add_child(pod)
	pod.position = anchors.pod[0]
	SliceOrbit.pod_body(pod)
	yard.set_meta("orbit_pod", pod)
	var tower := SignalTower.new()
	tower.name = "SignalTower"
	tower.world = yard
	yard.add_child(tower)
	tower.position = anchors.signal_tower[0]
	var locker := LockerCabinet.new()
	yard.add_child(locker)
	locker.setup(yard)
	locker.position = anchors.locker[0]
	var bay := BotBay.new()
	yard.add_child(bay)
	bay.setup(yard)
	bay.position = anchors.bot_bay[0]
	bay.rotation.y = anchors.bot_bay[1]
	var so := _home_crew(yard, crew)
	await get_tree().process_frame
	crew.tick(0.0)
	var mast := crew.surface.up_at(tower.global_position)
	var cabinet := crew.surface.up_at(locker.global_position)
	var back := crew.surface.up_at(bay.to_global(Vector3(0, 0, -0.95)))
	assert_true(crew._inside_building(crew.surface.up_at(pod.global_position)))
	for spot: Vector3 in [mast, cabinet, back]:
		assert_false(crew._inside_building(spot), "nothing stands on a marked build spot")
	assert_false(crew._inside_building(mast, 0.35, crew._walls_at(100)))
	GameState.flags.signal_tower = 1
	tower._show_built()
	locker._show(true)
	BotBay.mark_built(BotBay.HOME)
	await get_tree().process_frame
	crew.tick(0.0)
	for spot: Vector3 in [mast, cabinet, back]:
		assert_true(crew._inside_building(spot), "the purchase changes steering")
		assert_true(crew._inside_building(spot, 0.35, crew._walls_at(100)), "away routes see the same walls")
	for side: float in [-1.3, 1.3]:
		assert_true(crew._inside_building(crew.surface.up_at(bay.to_global(Vector3(side, 0, -0.2)))))
	var scale := crew.surface.up_at(yard.to_global(anchors.depot[0]))
	assert_true(crew._dry_street(_g.centers[100], scale))
	locker.position.x -= 4.0
	so._queue_home_obstacles()
	await get_tree().process_frame
	crew.tick(0.0)
	assert_false(crew._inside_building(cabinet), "reseating frees the previous footprint")
	var moved := crew.surface.up_at(locker.global_position)
	assert_true(crew._inside_building(moved))
	# Detaching a scene during the deferred refresh must not publish stale walls.
	locker.position.x += 4.0
	so._queue_home_obstacles()
	yard.remove_child(so)
	await get_tree().process_frame
	yard.add_child(so)
	crew.tick(0.0)
	assert_true(crew._inside_building(moved))
	assert_false(crew._inside_building(cabinet))
	GameState.flags = old[0]
	GameState.world = old[1]


func test_the_wave_uses_the_clear_side_of_the_view_without_moving_the_camera() -> void:
	var bay := BotBay.new()
	var lumi := Node3D.new()
	var cam := Camera3D.new()
	add_child_autofree(bay)
	add_child_autofree(lumi)
	add_child_autofree(cam)
	cam.current = true
	for side: float in [-1.0, 1.0]:
		lumi.position = Vector3(0.1, 0.0, 3.0)
		var angle := Basis(Vector3.UP, 0.55 * side)
		var pose := Transform3D(angle, lumi.position + angle.z * 7.0 + Vector3.UP)
		cam.global_transform = pose
		assert_gt(bay.rollout_direction(lumi).x * side, 0.5)
		assert_eq(cam.global_transform, pose)
		assert_true(cam.current)
		lumi.position = Vector3(side, 0.0, 2.0)
		assert_lt(bay.rollout_direction(lumi).x * side, -0.5, "Lumi occupies that side")
	lumi.position = Vector3(0.1, 0.0, 3.0)
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 64.0
	cam.look_at_from_position(Vector3(1.3, 0.65, 0.8), Vector3(0.1, 0.65, 3.0))
	assert_false(cam.is_position_in_frustum(Vector3(-1.25, 0.65, 2.0)))
	assert_true(cam.is_position_in_frustum(Vector3(1.25, 0.65, 2.0)))
	assert_gt(bay.rollout_direction(lumi).x, 0.5, "a tight view leaves one visible side")


## Lucas, 23 Dec: eight robots left the Bot Bay in a few seconds. That was the test player building
## past the Bay's minute. With endless money and a try every second, a Bay still makes one a minute.
func test_a_bay_makes_at_most_one_robot_a_minute_however_rich_and_eager() -> void:
	var old := [GameState.flags, GameState.stats, GameState.currencies]
	GameState.flags = {"bench_tier": 2, "research": {"done": [Research.robot_requirement("scoopie")]}}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.from_float(1e12), "parts": BigNum.from_float(1e9)}
	var crew: SphereCrew = _world().crew
	var yard := RolloutYard.new()
	add_child_autofree(yard)
	var fleet := SphereFleet.new()
	yard.fleet = fleet
	fleet.world = yard
	fleet.crew = crew
	yard.add_child(fleet)
	fleet.set_process(false)
	var bay := BotBay.new()
	yard.add_child(bay)
	bay.setup(yard)
	bay.global_position = crew.focus.global_position
	_home_crew(yard, crew)
	var made: Array[int] = []
	for second: int in 190:
		var n := fleet.count("scoopie")
		AutoplayBot.hire(fleet, bay, "scoopie")
		if fleet.count("scoopie") > n:
			made.append(second)
		fleet.advance_orders(1.0)
	assert_eq(made.size(), 3, "three robots in just over three minutes, at %s s" % [made])
	for i: int in range(1, made.size()):
		assert_gte(made[i] - made[i - 1], 60, "a full minute apart")
	GameState.flags = old[0]
	GameState.stats = old[1]
	GameState.currencies = old[2]


func test_paid_bay_waits_for_release_and_survives_continue(full: bool = use_parameters([false, true])) -> void:
	var old := [GameState.flags, GameState.stats, GameState.currencies]
	GameState.flags = {"bench_tier": 2, "research": {"done": [Research.robot_requirement("scoopie")]}}
	GameState.stats = {}
	var crew: SphereCrew = _world().crew
	var yard := RolloutYard.new()
	add_child_autofree(yard)
	var fleet := SphereFleet.new()
	yard.fleet = fleet
	fleet.world = yard
	fleet.crew = crew
	yard.add_child(fleet)
	GameState.currencies = {"cubes": fleet.build_cost("scoopie"), "parts": fleet.build_parts("scoopie").add_f(14.0)}
	var frame := SphereGrid.frame(_g.centers[100])
	var bay := BotBay.new()
	yard.add_child(bay)
	bay.setup(yard)
	bay.global_transform = Transform3D(frame * Basis(Vector3.UP, -PI * 0.5),
		crew.focus.global_position + frame * Vector3(8.0, 0.0, 7.6))
	_home_crew(yard, crew)
	var button := func() -> Dictionary:
		for item: Dictionary in BenchBots.rows(fleet, bay.build_point):
			if item.id == "build_scoopie":
				return item
		return {}
	var start: Dictionary = button.call()
	var receipts := []
	var on_payment := func(id: String, _balance: BigNum) -> void:
		receipts.append([id, fleet.bay_orders().has(bay.key), GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()])
	EventBus.currency_changed.connect(on_payment)
	assert_true(start.act.call())
	EventBus.currency_changed.disconnect(on_payment)
	assert_eq(receipts.size(), 2)
	for receipt: Array in receipts:
		assert_true(receipt[1], "an immediate save sees the order")
		assert_eq(receipt[2], 0.0)
		assert_almost_eq(receipt[3], 14.0, 0.001)
	assert_eq(fleet.count("scoopie"), 0)
	assert_eq(button.call().state, "busy")
	assert_false(fleet.start_order(bay, "scoopie"))
	var objective: Objectives = autofree(Objectives.new())
	objective.world = yard
	var steps: Array = Economy.read_json(Objectives.PATH)["objectives"]
	objective.chain = steps.filter(func(d: Dictionary) -> bool: return d.id == "robot")
	objective.revealed = true
	var was_loading := Loader.active
	Loader.active = true
	fleet._process(120.0)
	assert_eq(fleet.bay_orders()[bay.key].left, 60.0, "loading does not finish assembly")
	Loader.active = false
	yard.launching = true
	fleet._process(120.0)
	assert_eq(fleet.bay_orders()[bay.key].left, 60.0, "launch does not finish assembly")
	yard.launching = false
	fleet._process(27.0)
	Loader.active = was_loading
	bay._refresh_order_sign()
	assert_true(bay._order_sign.text.ends_with("00:33"))
	assert_gt(bay._order_sign.offset.x * bay._order_sign.pixel_size, BotBay.BADGE_R, "the timer starts beside the roof badge")
	assert_eq(bay._order_sign.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT)
	assert_true(objective.current().has("_assembly"))
	assert_eq(objective.step_price(), {})
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	fleet.advance_orders(32.0)
	assert_eq(button.call().desc, objective.current().desc)
	assert_false(str(button.call().desc).contains("1 min"))
	assert_eq(objective.progress()[1], "98%")
	assert_false(fleet.release_order(bay, "scoopie"))
	fleet.advance_orders(1.0)
	fleet.advance_orders(60.0)
	assert_eq(fleet.count("scoopie"), 0, "waits on the pad")
	assert_eq(objective.progress(), [-1.0, ""])
	assert_false(str(button.call().desc).contains("Return to"), "already at the Bay")
	bay._refresh_order_sign()
	assert_false(bay._order_sign.text.contains("00:"))
	assert_eq(objective.step_target(objective.current()).row, ["bots", "build_scoopie"])
	assert_eq(objective.step_target(objective.current()).pos, bay.stand_point())
	var remote := BotBay.new()
	yard.add_child(remote)
	remote.setup(yard, "4")
	remote.global_position = bay.global_position + Vector3.RIGHT * 25.0
	var task := {"site": "4", "bay_order": {"type": "scoopie", "left": 31.0}}
	var local := objective._far_card({"id": "visit_4"}, task)
	assert_false(objective.step_target(local).has("pos"))
	task.bay_order.left = 0.0
	local = objective._far_card({"id": "visit_4"}, task)
	assert_eq(objective.step_target(local).pos, remote.stand_point())
	assert_eq(objective.step_price(), {})
	# Automation may have filled every normal spot while the paid order ran.
	var added := fleet.crew_cap() if full else 0
	for i in added:
		crew.spawn("scoopie", 1, 100, crew.hub_cell, "Helper%d" % i, "clean")
	var ready: Dictionary = button.call()
	assert_eq(ready.state, "ready")
	assert_string_contains(ready.action, "Release")
	assert_true(ready.act.call())
	assert_false(ready.act.call())
	bay._refresh_order_sign()
	assert_false(bay._order_sign.visible)
	assert_eq(fleet.count("scoopie"), added + 1)
	if full:
		assert_eq(fleet.join_crew("scoopie"), "")
		assert_false(fleet.start_order(bay, "scoopie"))
		# A second receipt after a cap reduction must not stack overflow.
		var orders := fleet.bay_orders()
		orders[bay.key] = {"type": "scoopie", "left": 0, "paid": {"parts": 30, "cubes": 150}}
		assert_eq(fleet.release_role(bay, "scoopie"), "")
		orders.erase(bay.key)
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 14.0, 0.001)
	GameState.flags = old[0]
	GameState.stats = old[1]
	GameState.currencies = old[2]


func test_paid_first_hire_leaves_the_real_bay_and_its_prompt_stays_clear(side: float = use_parameters([-1.0, 1.0])) -> void:
	var old := [GameState.flags, GameState.stats, GameState.currencies]
	GameState.flags = {"bench_tier": 2, "research": {"done": [Research.robot_requirement("scoopie")]}}
	GameState.stats = {}
	var crew: SphereCrew = _world().crew
	var yard := RolloutYard.new()
	add_child_autofree(yard)
	var fleet := SphereFleet.new()
	yard.fleet = fleet
	fleet.world = yard
	fleet.crew = crew
	yard.add_child(fleet)
	GameState.currencies = {"cubes": fleet.build_cost("scoopie"), "parts": fleet.build_parts("scoopie").add_f(14.0)}
	var frame := SphereGrid.frame(_g.centers[100])
	var bay := BotBay.new()
	yard.add_child(bay)
	bay.setup(yard)
	bay.global_transform = Transform3D(frame * Basis(Vector3.UP, -PI * 0.5),
		crew.focus.global_position + frame * Vector3(8.0, 0.0, 7.6))
	_home_crew(yard, crew)
	await get_tree().process_frame
	crew.tick(0.0)
	assert_true(crew._inside_building(crew.surface.up_at(bay.to_global(Vector3(0, 0, -0.95)))))
	assert_false(crew._inside_building(crew.surface.up_at(bay.build_point())), "the back wall leaves the launch pad open")
	crew.focus.global_position = bay.to_global(Vector3(side * 0.35, 0.0, 2.0))
	var opening := tr("E   open the Bot Bay")
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(hud)
	hud.world = yard
	hud.patch = autofree(Patch.new())
	hud.patch.prompt = opening
	hud._currency._warm = 0.0
	hud._on_modal(false)
	assert_ne(hud._prompt.text, "")
	hud._on_modal(true)
	var messages: Array[String] = []
	var on_toast := func(text: String, _kind: String) -> void: messages.append(text)
	EventBus.toast.connect(on_toast)
	var camp: Camp = autofree(Camp.new())
	camp.world = yard
	camp._on_built("bot_bay")
	assert_true(yard.get_node_or_null("MachineReveal") is MachineReveal, "the Bay still lights up")
	assert_eq(messages.size(), 0, "no stale build toast over the robot")
	var robot := fleet.build("scoopie", bay.build_point())
	EventBus.toast.disconnect(on_toast)
	assert_not_null(robot)
	if robot:
		assert_has(messages, tr("Meet %s! Your first Scoopie is on cleanup duty.") % robot.robot_name)
		var unit := crew.units[0]
		var start := crew.surface.up_at(bay.build_point())
		assert_lt(start.angle_to(crew.unit_dir(unit)) * crew.surface.radius, 0.05, "on the pad, even between hex centres")
		hud._on_modal(false)
		assert_eq(hud._prompt.text, "", "no stale button even before the HUD ticks")
		assert_eq(hud.patch.prompt, opening, "interact still works")
		assert_eq(HUD._field_prompt(yard, "pick_up"), "pick_up")
		assert_eq(GameState.get_currency("parts").to_float(), 14.0)
		var chip: Dictionary = hud._currency._chip_map.parts
		assert_string_contains(chip.label.text, "14")
		assert_eq(chip.delta_label.text, "", "the chip keeps the balance without a second price")
		GameState.refund_currency("parts", BigNum.from_float(5.0))
		assert_eq(chip.delta_label.text, "+5", "a real gain still shows during the wave")
		_run(crew, 2.1)
		var at := bay.to_local(crew.surface.ground(crew.unit_dir(unit)))
		assert_gt(at.z, 1.6, "through the open mouth")
		assert_lt(at.x * side, -0.85, "Scoopie steps past Lumi on the free side")
		assert_eq(HUD._field_prompt(yard, opening), "", "clear during the wave")
		_run(crew, 1.6)
		assert_ne(str(unit.mode), "hello")
		assert_eq(HUD._field_prompt(yard, opening), opening)
		# Resume the same crew and buy again. Only the original helper
		# received the introduction, and the new hire still has its receipt.
		GameState.flags = GameState.to_dict()["flags"].duplicate(true)
		crew.from_dict(crew.to_dict())
		assert_true(Once.done("first_robot_rollout") and Once.done("toast_first_robot"))
		assert_eq(str(crew.units[0].name), robot.robot_name)
		assert_ne(str(crew.units[0].mode), "hello")
		GameState.currencies = {"cubes": fleet.build_cost("scoopie"), "parts": fleet.build_parts("scoopie")}
		messages.clear()
		EventBus.toast.connect(on_toast)
		var second := fleet.build("scoopie", bay.build_point())
		EventBus.toast.disconnect(on_toast)
		assert_not_null(second)
		if second:
			assert_eq(messages.size(), 1)
			assert_has(messages, tr("%s %s is built. It starts cleaning.") % [tr("Scoopie"), second.robot_name])
	GameState.flags = old[0]
	GameState.stats = old[1]
	GameState.currencies = old[2]
	await get_tree().process_frame


func test_paid_hires_leave_the_active_bay_without_stacking(yard_case: String = use_parameters(["home", "away", "wall", "budget"])) -> void:
	var old := [GameState.flags, GameState.stats, GameState.currencies, JunkCube.planet_radius]
	GameState.flags = {"bench_tier": 2, "research": {"done": [
		Research.robot_requirement("scoopie"), Research.robot_requirement("haulbug")]}}
	GameState.stats = {}
	Once.take("first_robot_rollout")
	Once.take("toast_first_robot")
	var crew: SphereCrew = _world().crew
	crew.hubs = PackedInt32Array([crew.hub_cell, _far_hub()])
	JunkCube.planet_radius = crew.surface.radius
	var site := 1 if yard_case in ["away", "wall"] else 0
	var hub := crew.hubs[site]
	var yard := RolloutYard.new()
	add_child_autofree(yard)
	var fleet := SphereFleet.new()
	fleet.world = yard
	fleet.crew = crew
	yard.fleet = fleet
	yard.add_child(fleet)
	var bay := BotBay.new()
	yard.add_child(bay)
	bay.key = str(site)
	bay.add_to_group("bot_bay")
	var basis := SphereGrid.frame(_g.centers[hub])
	bay.global_transform = Transform3D(basis * Basis(Vector3.UP, -PI * 0.5),
		crew.surface.ground(_g.centers[hub]) + basis * Vector3(8.0, 0.0, 7.6))
	crew.focus.global_position = bay.stand_point()
	var pad := crew.surface.up_at(bay.build_point())
	if yard_case == "wall":
		crew.set_obstacles("bay", [[pad, 0.7]])
		crew._refresh_swarm_obstacles(2.0)
	if yard_case == "budget":
		crew.max_near = 1
	var starts: Array[Vector3] = []
	# The menu can stay open for several hires without a single game tick.
	for kind: String in ["haulbug", "scoopie", "haulbug", "scoopie", "haulbug", "scoopie"]:
		GameState.currencies = {"cubes": fleet.build_cost(kind), "parts": fleet.build_parts(kind)}
		var robot := fleet.build(kind, bay.build_point())
		assert_not_null(robot)
		if not robot:
			break
		var hired := crew.units.back() as Dictionary
		var at := crew.unit_dir(hired)
		assert_eq(int(hired.hub), hub)
		assert_almost_eq(GameState.get_currency("cubes").to_float(), 0.0, 0.001)
		assert_almost_eq(GameState.get_currency("parts").to_float(), 0.0, 0.001)
		if yard_case == "wall":
			assert_false(crew._inside_building(at))
		elif starts.is_empty():
			assert_lt(pad.angle_to(at) * crew.surface.radius, 0.05, "the actual pad is free")
		for earlier: Vector3 in starts:
			assert_gt(earlier.angle_to(at) * crew.surface.radius, 1.35, "clear space between workers")
		assert_gt(crew._focus_dist(at), 1.1, "leave Lumi room to use the Bay")
		starts.append(at)
	var saved := crew.to_dict()
	if yard_case == "budget":
		assert_eq(crew.near_count(), 1, "even records have their own start position")
	else:
		_run(crew, 1.7, 0.05)
		for i: int in starts.size():
			var at := crew.unit_dir(crew.units[i])
			for j: int in i:
				assert_gt(at.angle_to(crew.unit_dir(crew.units[j])) * crew.surface.radius, 1.2, "clear through the greeting")
	crew.from_dict(saved)
	for i: int in starts.size():
		assert_lt(crew.unit_dir(crew.units[i]).angle_to(starts[i]) * crew.surface.radius, 0.05)
		assert_ne(crew.units[i].mode, "hello", "Continue cannot replay an introduction")
	GameState.flags = old[0]
	GameState.stats = old[1]
	GameState.currencies = old[2]
	JunkCube.planet_radius = old[3]
	await get_tree().process_frame


func test_more_robots_clean_faster_and_the_readout_says_so() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	crew.spawn("scoopie", 0, 100)
	var one: Dictionary = CrewTalk.hub_summary(crew, 100)
	assert_eq(int(one["robots"]), 1)
	assert_between(float(one["hexes_per_hour"]), 10.0, 30.0, "a Mk I Scoopie: roughly 18 hexes an hour")
	crew.spawn("scoopie", 0, 100)
	crew.spawn("scoopie", 1, 100)
	crew.spawn("haulbug", 0, 100)
	var four: Dictionary = CrewTalk.hub_summary(crew, 100)
	assert_eq(int(four["robots"]), 4)
	assert_gt(float(four["hexes_per_hour"]), float(one["hexes_per_hour"]) * 3.2, "three Scoopies, one of them Mk II")
	assert_true(str(four["text"]).contains("4"))
	assert_eq(int(CrewTalk.hub_summary(crew, 5)["robots"]), 0)
	assert_eq(str(CrewTalk.hub_summary(crew, 5)["text"]), tr("No robots here yet"))
	# Measured: three Scoopies clean about three times what one does.
	var w1: Dictionary = _world()
	(w1["crew"] as SphereCrew).focus = null  # all far: run_far steps them
	(w1["crew"] as SphereCrew).spawn("scoopie", 0, 100)
	(w1["crew"] as SphereCrew).run_far(900.0, 0.5)
	var w3: Dictionary = _world()
	(w3["crew"] as SphereCrew).focus = null
	for i: int in 3:
		(w3["crew"] as SphereCrew).spawn("scoopie", 0, 100)
	(w3["crew"] as SphereCrew).run_far(900.0, 0.5)
	var j1: float = float((w1["crew"] as SphereCrew).units[0]["log"]["junk"])
	var j3: float = 0.0
	for u: Dictionary in (w3["crew"] as SphereCrew).units:
		j3 += float(u["log"]["junk"])
	assert_gt(j3, j1 * 2.6, "3 robots: %.0f units against %.0f for one" % [j3, j1])


func test_transfer_moves_a_robot_to_another_hub() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var far: int = _far_hub()
	crew.hubs = PackedInt32Array([100, far])
	crew.spawn("scoopie", 0, 100, 100)
	crew.spawn("scoopie", 0, 100, 100)
	assert_eq(crew.transfer_some(100, far, 1), 1)
	assert_eq(crew.hub_robots(far).size(), 1)
	assert_eq(crew.hub_robots(100).size(), 1)
	var u: Dictionary = crew.hub_robots(far)[0]
	assert_lt(_g.distance_m(crew.unit_cell(u), far), 30.0, "it stands at the new hub")
	crew.run_far(120.0, 0.5)
	assert_gt(float(u["log"]["junk"]), 0.0, "and cleans there")


func test_hub_log_and_hubs_survive_a_save() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var far: int = _far_hub()
	crew.hubs = PackedInt32Array([100, far])
	crew.spawn("scoopie", 0, far, far)
	crew.spawn("haulbug", 0, far, far)
	crew.run_far(400.0, 0.5)
	crew.set_zone_cell("clean", 101, true)
	var d: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	var w2: Dictionary = _world()
	var c2: SphereCrew = w2["crew"]
	c2.hubs = crew.hubs
	c2.from_dict(d)
	assert_eq(c2.hub_robots(far).size(), 2, "robots keep their hub")
	assert_almost_eq(float(c2.hub_log[far]["cubes"]), float(crew.hub_log[far]["cubes"]), 0.01)
	assert_true((c2.zones["clean"] as Dictionary).has(101))


func test_away_note_is_one_line_and_only_when_there_is_something_to_say() -> void:
	assert_eq(CrewTalk.away_text(0, 0.0), "")
	assert_true(CrewTalk.away_text(14, 0.0).contains("14"))
	var both: String = CrewTalk.away_text(14, 320.0)
	assert_true(both.contains("14") and both.contains("320"))
	assert_false(both.contains("\n"))


func test_away_note_shows_once_on_return() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var far: int = _far_hub()
	crew.hubs = PackedInt32Array([100, far])
	crew.spawn("scoopie", 0, far, far)
	crew.spawn("haulbug", 0, far, far)
	var oc := OrbitCrews.new()
	oc.set_process(false)
	add_child_autofree(oc)
	oc.crew = crew
	var got: Array = []
	var on_toast: Callable = func(text: String, _kind: String) -> void: got.append(text)
	EventBus.toast.connect(on_toast)
	for i: int in 200:  # Lumi at hub 100; the far crew works 400 s unwatched
		crew.run_far(2.0, 0.5)
		oc._away_tick(2.0)
	assert_eq(got.size(), 0, "nothing while he is away")
	(w["lumi"] as Node3D).global_position = (w["surface"] as SphereSurface).ground(_g.centers[far])
	oc._away_tick(1.0)
	assert_eq(got.size(), 1, "one note on return")
	oc._away_tick(1.0)
	crew.run_far(30.0, 0.5)
	oc._away_tick(1.0)
	assert_eq(got.size(), 1, "and not again while he stays")
	EventBus.toast.disconnect(on_toast)


func test_command_view_offers_only_jobs_you_have_robots_for() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var cmd := SphereCommand.new()
	cmd.crew = crew
	cmd.grid = _g
	cmd.surface = w["surface"]
	add_child_autofree(cmd)
	assert_eq(cmd.roles(), ["clean"] as Array[String])
	crew.spawn("scoopie", 0, 100)
	crew.spawn("haulbug", 0, 100)
	assert_eq(cmd.roles(), ["clean"] as Array[String], "Haul Bugs follow the bales: nothing to paint")
	cmd.next_role()  # [v13goals] no waterers: one job to paint
	assert_eq(cmd.role, "clean")
	var lines: Array = CommandOverlay.card_lines(cmd)
	var all: String = ""
	for l: Dictionary in lines:
		all += str(l["text"]) + "|"
	assert_true(all.contains("2"), "the card counts the hub's robots: %s" % all)
	assert_true(all.contains(tr("Cleaners")) and all.contains(tr("Haulers")), "with a legend row per job: %s" % all)
	var hints: Array = CommandOverlay.hint_lines(cmd)
	assert_eq(str(hints[0]), tr("Pick a dirty hex to clean first."))
	cmd.using_pad = true
	assert_true(str(CommandOverlay.hint_lines(cmd)[1]).contains("A"), "the pad gets pad keys")
	cmd._brush(100, 1)
	assert_eq(str(CommandOverlay.hint_lines(cmd)[0]), tr("Your robots will work here first."))
	cmd._brush(100, -1)
	assert_eq(str(CommandOverlay.hint_lines(cmd)[0]), hints[0], "erasing the last block restores the instruction")
	crew.set_zone_cell("clean", 100, true)
	cmd.painted_now = 0
	assert_eq(str(CommandOverlay.hint_lines(cmd)[0]), tr("Your robots will work here first."), "a saved zone still counts when reopening Command")
	assert_true(CommandOverlay.other_bases(crew, 100).is_empty(), "one base: no other-bases rows")


## [v6crew] The card also lists the other bases' crews, so one glance shows every robot.
func test_command_card_lists_other_bases() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var far: int = _far_hub()
	crew.hubs = PackedInt32Array([100, far])
	crew.spawn("scoopie", 0, far, far)
	crew.spawn("scoopie", 0, far, far)
	var rows: Array = CommandOverlay.other_bases(crew, 100)
	assert_eq(rows.size(), 2, "a header and one row: %s" % [rows])
	assert_true(str(rows[1]["text"]).contains("2"), "the row counts that base's robots: %s" % rows[1]["text"])
	assert_true(CommandOverlay.other_bases(crew, far).is_empty(), "seen from the far base, the start base has none")


## No dead ends: every type goes from built to working, and what it bales is cashed, also after
## a save and a load in the middle and with Lumi far away.
func test_every_robot_type_works_from_build_to_cash_across_a_save() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	crew.focus = null  # Lumi is far: every robot is a record
	crew.spend_seeds = false
	var hub_ring: PackedInt32Array = _g.cells_around(100, 3)
	var lake: int = hub_ring[20]
	(w["cells"] as SphereCells).set_state(lake, 5)
	(w["cells"] as SphereCells).set_junk(lake, 1.0)
	for c: int in [hub_ring[8], hub_ring[9]]:  # clean ground to plant, and one planted hex to water
		(w["cells"] as SphereCells).set_junk(c, 0.0)
		(w["cells"] as SphereCells).set_state(c, 1)
	(w["cells"] as SphereCells).set_state(hub_ring[9], 2)
	for t: String in ["scoopie", "haulbug", "skimmer", "multibot"]:  # [v13goals] no Seedling or Drip
		crew.greet(crew.spawn(t, 0, 100))
	crew.run_far(300.0, 0.5)
	var d: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	crew.from_dict(d)
	assert_eq(crew.robots().size(), 4, "all four come back from the save")
	crew.run_far(900.0, 0.5)
	var by: Dictionary = {}
	for u: Dictionary in crew.robots():
		by[str(u["type"])] = u
		assert_ne(str(u["mode"]), "hello", "%s is past its hello" % u["type"])
	assert_gt(float(by["scoopie"]["log"]["junk"]), 100.0, "the Scoopie scooped")
	assert_gt(float(by["multibot"]["log"]["junk"]), 100.0, "the Multibot cleaned")
	assert_gt(float(by["skimmer"]["log"]["junk"]), 5.0, "the Skimmer skimmed the lake")
	assert_gt(float(by["haulbug"]["log"]["hauled"]), 5.0, "the Haul Bug carried the bales")
	assert_gt(crew.cashed, 0.0, "and they were cashed")
	for u: Dictionary in crew.robots():
		assert_ne(CrewTalk.line(crew, u), "", "%s always has a line" % u["type"])


## [v6crew] Haul Bug weaving: a hex path is pulled into straight runs over open ground, but never
## across a blocked hex or close by a building circle.
func test_hex_paths_are_pulled_straight_but_not_through_walls() -> void:
	var w: Dictionary = _world(false)
	var crew: SphereCrew = w["crew"]
	var far: int = _g.cells_around(100, 6)[_g.cells_around(100, 6).size() - 1]
	var p: PackedInt32Array = crew.route(100, far)
	assert_gt(p.size(), 4, "a path several hexes long")
	var dirs: Array[Vector3] = []
	var on: Dictionary = {}
	for c: int in p:
		on[c] = true
	for i: int in range(1, p.size()):
		dirs.append(_g.centers[p[i]])
	var pulled: Array[Vector3] = crew.pull_path(_g.centers[100], dirs, on, "clean")
	assert_lt(pulled.size(), dirs.size(), "open ground: fewer corners (%d of %d)" % [pulled.size(), dirs.size()])
	assert_eq(pulled[pulled.size() - 1], dirs[dirs.size() - 1], "the end point is kept")
	# A prop right on the straight line keeps the corner.
	var mid: Vector3 = _g.centers[100].slerp(_g.centers[far], 0.5).normalized()
	crew.swarm.obstacles = [[mid, 2.0]]
	assert_false(crew.clear_run(_g.centers[100], _g.centers[far], {}, "clean"), "a building on the line blocks the straight run")
	crew.swarm.obstacles = []
	assert_true(crew.clear_run(_g.centers[100], _g.centers[far], on, "clean"))


## [v6crew] With bales aboard a Haul Bug picks the one on its way home, not one behind it; and a
## bale right by one another hauler is fetching costs more (they spread out).
func test_haul_bugs_pick_bales_on_the_way_and_spread_out() -> void:
	var w: Dictionary = _world(false)
	var crew: SphereCrew = w["crew"]
	var ring: PackedInt32Array = _g.cells_around(100, 4)
	var here: int = ring[ring.size() - 1]
	var home: Vector3 = crew.drop_dir(100)
	var toward: Vector3 = _g.centers[here].slerp(home, 0.35).normalized()
	var me: Vector3 = _g.centers[here]
	var away: Vector3 = (me + (me - toward)).normalized()
	var hb: Dictionary = crew.spawn("haulbug", 0, here, 100)
	var on_way := {"cell": _g.cell_at(toward), "dir": toward, "claimed": ""}
	var behind := {"cell": _g.cell_at(away), "dir": away, "claimed": ""}
	var none: Array[Vector3] = []
	assert_lt(crew._haul_score(hb, here, on_way, 1, none), crew._haul_score(hb, here, behind, 1, none), "on the way home wins with a bale aboard")
	var taken: Array[Vector3] = [toward]
	assert_gt(crew._haul_score(hb, here, on_way, 0, taken), crew._haul_score(hb, here, on_way, 0, none), "a bale by another's costs more")


## [v6crew] Each hauler of a hub unloads at its own slot, and the slots are a body length apart.
func test_haulers_get_their_own_drop_slots() -> void:
	var w: Dictionary = _world(false)
	var crew: SphereCrew = w["crew"]
	crew.depot_points[100] = _g.centers[100]
	var spots: Array[Vector3] = []
	for i: int in 4:
		spots.append(crew._drop_spot(crew.spawn("haulbug", 0, 100, 100)))
	for i: int in spots.size():
		for j: int in range(i + 1, spots.size()):
			assert_gt(spots[i].angle_to(spots[j]) * crew.surface.radius, 2.5, "slots %d and %d apart" % [i, j])


## [v6crew] Mk tiers show on the bot: rank pips round its lamp, and its line names the tier.
func test_mk_tier_shows_as_rank_pips_and_in_its_line() -> void:
	assert_eq(BotBadge.pips_for(0), 0)
	assert_eq(BotBadge.pips_for(1), 2)
	assert_eq(BotBadge.pips_for(3), 4)
	var bd := BotBadge.new()
	add_child_autofree(bd)
	bd.setup("clean", 1.0, 2)
	var rk: Node = bd.get_node_or_null("Ranks")
	assert_not_null(rk)
	assert_eq(rk.get_child_count(), 3, "Mk III: three pips")
	bd.set_tier(0)
	assert_null(bd.get_node_or_null("Ranks"), "Mk I: none")
	var w: Dictionary = _world()
	var u: Dictionary = (w["crew"] as SphereCrew).spawn("scoopie", 1, 100)
	assert_true(CrewTalk.look_text(w["crew"], u).contains(Economy.tier_name(1)), CrewTalk.look_text(w["crew"], u))
	# The old rank strip is detached immediately and freed at frame end.
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(rk), "the old rank strip was released")


func test_multibot_keeps_hauling_after_continue_and_in_telescope() -> void:
	var crew: SphereCrew = _world()["crew"]
	crew.spawn("scoopie", 0, 100)
	crew.spawn("multibot", 0, 100)["role"] = "haul"
	var saved := crew.to_dict()
	crew.from_dict(saved)
	assert_eq(crew.robots()[1]["role"], "haul")
	assert_eq(SphereRobotKinds.role_of("multibot"), "clean", "pre-role saves still clean")
	assert_eq(SphereRobotKinds.role_of("scoopie", "haul"), "clean", "specialists keep their job")
	saved["robots"][0]["unit_rate"] = 2.0
	saved["robots"][0]["efficiency"] = 1.0
	var snap := RemoteProgress.globe_snapshot({}, {"robots": saved, "crew_regions": {"pct": [0, 1], "hubs": {}}})
	var fleet: Array = snap["robots"]
	var work := CrewRate.fleet_work(fleet, 10.0)
	assert_eq(work["units"], 20.0, "the hauler does no scooping and the telescope reads the saved rate")
	assert_eq(work["cubes"], 15.0, "the Multibot delivers the cleaner's bales")
	assert_eq(SphereWork.split_roles(fleet)[1].size(), 1, "it also hauls for skimmers")
	fleet.reverse()
	assert_eq(CrewRate.fleet_work(fleet, 10.0)["cubes"], 15.0, "a hauler first in the roster does not set the price")
	assert_eq(SphereRobotKinds.saved_role({"type": "multibot", "carry": [8.0]}), "haul")


func test_command_tracks_a_requested_worker_from_empty_and_busy_yards() -> void:
	var old := GameState.flags
	GameState.flags = {}
	var w := _world()
	var crew: SphereCrew = w.crew
	var far := _far_hub()
	crew.hubs = PackedInt32Array([100, far])
	var yard := RolloutYard.new()
	add_child_autofree(yard)
	yard.fleet = SphereFleet.new()
	yard.add_child(yard.fleet)
	yard.fleet.crew = crew
	crew.world = yard
	var fab := BotFabricator.new()
	fab.name = "BotFabricator"
	fab.world = yard
	yard.add_child(fab)
	fab.set_process(false)
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.crew = crew
	cmd.surface = w.surface
	var unit := crew.spawn("haulbug", 0, far, far)
	var state := BotFabricator.state("verdance")
	state.built = true
	state.latest_request = {"slot": unit.slot, "hub": far, "name": unit.name, "type": unit.type, "site": 1}
	unit.mode = "hello"
	var rows := CommandOverlay.card_lines(cmd)
	var activity := rows.map(func(row: Dictionary) -> String: return str(row.text))
	assert_has(activity, "%s  →  %s" % [unit.name, HubPlan.hub_name("verdance", 1)])
	assert_has(activity, tr("Just built. Looking around."))
	crew.spawn("scoopie", 0, 100)
	unit.mode = "to_depot"
	rows = CommandOverlay.card_lines(cmd)
	activity = rows.map(func(row: Dictionary) -> String: return str(row.text))
	assert_has(activity, tr("Carrying bales home."))
	assert_false(activity.has(tr("Just built. Looking around.")))
	var short := CommandOverlay.card_lines(cmd, 198)
	var height := 14.0
	for row: Dictionary in short:
		height += CommandOverlay._row_height(row)
	assert_lte(height, 198.0)
	assert_eq(short.back().text, rows.back().text, "a short card keeps the other yard")
	unit.hub = 100
	assert_true(CommandOverlay._dispatch(crew).is_empty(), "the worker left its assigned yard")
	GameState.flags = old


func test_hover_label_avoids_command_card_and_paint_hints() -> void:
	var card := Rect2(22, 96, 375, 406)
	var screen := Vector2(1280, 720)
	for point: Vector2 in [Vector2(0, 0), Vector2(90, 152), Vector2(1279, 719)]:
		var box := CommandOverlay._look_rect(point, 350, screen, card)
		assert_false(box.intersects(card))
		assert_gte(box.position.y, 86.0)
		assert_true(Rect2(Vector2.ZERO, screen).encloses(box))


func test_command_names_only_the_mouse_and_the_key_that_opened_it() -> void:
	var w := _world()
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.crew = w["crew"]
	cmd.grid = _g
	cmd.surface = w["surface"]
	var original := InputMap.action_get_events("cube")
	assert_string_contains(CommandOverlay.hint_lines(cmd, true)[1], "Right-click")
	assert_eq(CommandOverlay.hint_lines(cmd, true)[1], CommandOverlay.hint_lines(cmd, false)[1])
	# Painting with keys works, but the screen only ever names the mouse and Juno's key.
	var mouse_line := str(CommandOverlay.hint_lines(cmd)[1])
	cmd._keyboard_aim = true
	cmd._paint_key = KEY_X
	assert_eq(CommandOverlay.hint_lines(cmd)[1], mouse_line)
	Settings.set_binding("cube", Settings._key(KEY_I))
	assert_eq(CommandOverlay.hint_lines(cmd)[1], mouse_line)
	Settings._set_events("cube", original)
	cmd.using_pad = true
	assert_eq(CommandOverlay.hint_lines(cmd, true)[1], CommandOverlay.hint_lines(cmd, false)[1])


class SignalWorld extends Node:
	var orbit: SliceOrbit


func test_juno_signal_follows_lumi_tower_and_restored_sites_not_zoom() -> void:
	var scene := _world()
	var crew: SphereCrew = scene.crew
	var world := SignalWorld.new()
	add_child_autofree(world)
	crew.world = world
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.globe = autofree(OrbitPlanet.new())
	var sm: SiteManager = autofree(SiteManager.new())
	world.orbit.globe.site_manager = sm
	sm.grid = _g
	var far := _g.cell_at(-_g.centers[100])
	sm.sites = [{"cell": 100}, {"cell": far}]
	sm.built = PackedByteArray([1, 0])
	sm.levels = PackedInt32Array([1, 1])
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.grid = _g
	cmd.crew = crew
	cmd.surface = scene.surface
	cmd.cam = autofree(SphereCam.new())
	var previous := GameState.flags
	GameState.flags = {"signal_tower": 1}
	cmd.refresh_signal(0.3)
	assert_true(cmd.in_signal(100))
	assert_false(cmd.in_signal(far))
	assert_gt(cmd.signal_edges.size(), 0)
	cmd.cam.view = "command"
	cmd.cam.zoom_by(100.0)
	assert_eq(cmd.cam.command_height, 1600.0)
	cmd.cam.command_focus = _g.centers[far]
	cmd.refresh_signal(0.3)
	assert_false(cmd.focus_in_signal())
	var unit := {"bot": null, "rec": {"dir": _g.centers[far]}}
	assert_false(cmd.worker_visible(unit))
	cmd._brush(far, 1)
	assert_false(crew.zones.get("clean", {}).has(far))
	assert_true(cmd.order_nearest(far).is_empty())
	assert_eq(cmd.dispatch_hint, cmd.signal_hint())
	var sample := -1
	for c: int in _g.cell_count():
		if _g.great_circle_m(_g.centers[100], _g.centers[c]) > 210.0 and _g.great_circle_m(_g.centers[100], _g.centers[c]) < 300.0:
			sample = c
			break
	assert_false(cmd.in_signal(sample))
	var frame := Rect2(40, 40, 800, 600)
	var pilot := Vector2(240, 240)
	var pin := Vector2(400, 320)
	var bearing := pin - pilot
	assert_eq(CommandOverlay.route_pin(frame, pilot, pin, bearing, cmd.in_signal(sample)), Vector2(840, 540))
	assert_eq(CommandOverlay.route_pin(frame, pilot, null, Vector2.UP, false), Vector2(240, 40))
	assert_eq(CommandOverlay.route_pin(frame, pilot, null, Vector2.LEFT, false), Vector2(40, 240))
	assert_eq(CommandOverlay.route_pin(frame, null, null, Vector2.DOWN, false), Vector2(440, 640))
	GameState.flags.signal_tower = 3
	cmd.refresh_signal(0.3)
	assert_true(cmd.in_signal(sample))
	assert_eq(CommandOverlay.route_pin(frame, pilot, pin, bearing, cmd.in_signal(sample)), pin)
	sm.built[1] = 1
	cmd.refresh_signal(0.3)
	assert_true(cmd.in_signal(far))
	assert_true(cmd.focus_in_signal())
	assert_true(cmd.worker_visible(unit))
	sm.built[1] = 0
	scene.lumi.global_position = scene.surface.ground(_g.centers[far])
	cmd.refresh_signal(0.3)
	assert_true(cmd.in_signal(far))
	assert_true(cmd.in_signal(100))
	GameState.flags = previous


func test_finder_searches_once_without_cleaning_or_holding_the_block() -> void:
	var old := GameState.currencies
	GameState.currencies = {}
	var crew: SphereCrew = _world().crew
	var u := crew.spawn("finder", 0, 100)
	assert_eq(u.role, "find")
	assert_false("finder" in BotFabricator.types())
	var before := crew.cells.junk.duplicate()
	_run(crew, 22.0)
	assert_eq(crew.searched.size(), 1)
	assert_eq(GameState.get_currency("parts").to_float(), 2.0)
	assert_eq(crew.cells.junk, before)
	assert_true(crew.bales.is_empty())
	assert_true(crew._claimed.is_empty())
	var saved := JSON.parse_string(JSON.stringify(crew.to_dict())) as Dictionary
	crew.from_dict(saved)
	assert_eq(crew.units[0].role, "find")
	assert_eq(crew.searched.size(), 1)
	for cell: int in crew.searched:
		assert_false(crew.wants("find", cell))
		assert_true(crew.wants("clean", cell))
	_run(crew, 40.0)
	assert_gt(crew.searched.size(), 1)
	assert_eq(crew.cells.junk, before)
	assert_eq(GameState.get_currency("parts").to_float(), 2.0 * crew.searched.size())
	GameState.currencies = old


func test_only_one_finder_can_be_ordered_across_two_bays() -> void:
	var old := [GameState.flags, GameState.currencies, GameState.stats, GameState.orbit, PlanetCfg.current]
	PlanetCfg.current = "verdance"
	GameState.orbit = {"bot_bays": {"1": true}}
	GameState.flags = {"bench_tier": 2, "research": {"done": ["haul_rig"]}}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.from_float(5000), "parts": BigNum.from_float(500)}
	var yard := RolloutYard.new()
	add_child_autofree(yard)
	var fleet := SphereFleet.new()
	yard.fleet = fleet
	fleet.world = yard
	fleet.crew = _world().crew
	yard.add_child(fleet)
	var home := BotBay.new()
	var far := BotBay.new()
	yard.add_child(home)
	yard.add_child(far)
	home.setup(yard)
	far.setup(yard, "1")
	home.global_position = fleet.crew.focus.global_position
	assert_true(fleet.start_order(home, "finder"), fleet.build_block_reason("finder"))
	assert_false(fleet.start_order(far, "finder"))
	assert_false(fleet.release_order(home, "finder"))
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	fleet.advance_orders(60.0)
	assert_true(fleet.release_order(home, "finder"))
	assert_eq(fleet.count("finder"), 1)
	assert_false(fleet.start_order(far, "finder"))
	assert_false(fleet.release_order(home, "finder"))
	assert_almost_eq(GameState.get_currency("parts").to_float(), 485.0, 0.001)
	GameState.flags = old[0]
	GameState.currencies = old[1]
	GameState.stats = old[2]
	GameState.orbit = old[3]
	PlanetCfg.current = old[4]
	await get_tree().process_frame  # Flush the queued rollout receipt before GUT counts orphans.


## Two Bays sold the same robot at the first one's price while both were being put together.
func test_a_robot_on_order_at_one_bay_raises_the_price_at_the_next() -> void:
	var old := [GameState.flags, GameState.currencies, GameState.stats, GameState.orbit, PlanetCfg.current]
	PlanetCfg.current = "verdance"
	GameState.orbit = {"bot_bays": {"1": true}}
	GameState.flags = {"bench_tier": 2, "research": {"done": ["salvage_logic"]}}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.from_float(5000), "parts": BigNum.from_float(500)}
	var yard := RolloutYard.new()
	add_child_autofree(yard)
	var fleet := SphereFleet.new()
	yard.fleet = fleet
	fleet.world = yard
	fleet.crew = _world().crew
	yard.add_child(fleet)
	var home := BotBay.new()
	var far := BotBay.new()
	yard.add_child(home)
	yard.add_child(far)
	home.setup(yard)
	far.setup(yard, "1")
	home.global_position = fleet.crew.focus.global_position
	var first := fleet.build_cost("scoopie").to_float()
	var first_parts := fleet.build_parts("scoopie").to_float()
	var second := fleet.build_cost("scoopie", 1).to_float()
	var second_parts := fleet.build_parts("scoopie", 1).to_float()
	var driver := fleet.build_cost("haulbug").to_float()
	assert_gt(second, first)
	assert_true(fleet.start_order(home, "scoopie"), fleet.build_block_reason("scoopie"))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 5000.0 - first, 0.001)
	assert_eq(fleet.build_cost("scoopie").to_float(), second, "as if the first had rolled out already")
	assert_eq(fleet.build_cost("haulbug").to_float(), driver, "another kind keeps its price")
	assert_true(fleet.start_order(far, "scoopie"), fleet.build_block_reason("scoopie"))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 5000.0 - first - second, 0.001)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 500.0 - first_parts - second_parts, 0.001)
	var third := fleet.build_cost("scoopie").to_float()
	fleet.advance_orders(60.0)
	assert_true(fleet.release_order(home, "scoopie"))
	assert_eq(fleet.build_cost("scoopie").to_float(), third, "the release does not change it")
	GameState.flags = old[0]
	GameState.currencies = old[1]
	GameState.stats = old[2]
	GameState.orbit = old[3]
	PlanetCfg.current = old[4]
	await get_tree().process_frame  # Flush the queued rollout receipt before GUT counts orphans.


func test_clean_ground_cannot_accept_an_invisible_cleanup_order() -> void:
	var w := _world()
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.crew = w.crew
	cmd.grid = _g
	cmd.surface = w.surface
	var cells := cmd.crew.cells
	assert_true(cmd.can_highlight(100))
	cells.set_junk(100, 0.0)
	cells.set_state(100, 1)
	assert_false(cmd.can_highlight(100))
	cmd._brush(100, 1)
	assert_eq(cmd.painted_now, 0)
	assert_false(cmd.crew.zones.get("clean", {}).has(100))
	cmd.role = "plant"
	assert_true(cmd.can_highlight(100))
	cmd._brush(100, 1)
	assert_true(cmd.crew.zones.plant.has(100))


func test_shore_help_requires_spare_and_resume_on_arrival_or_timeout() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var c := -1
	for candidate: int in _g.cells_around(100, 6):
		if _g.distance_m(100, candidate) > 30 and _g.distance_m(100, candidate) < 50:
			c = candidate
			break
	assert_ne(c, -1)
	var shore: int = _g.neighbors(c)[0]
	w.cells.state[shore] = 5
	assert_eq(crew._shore_ground(c), "sand")
	for n: int in _g.neighbors(c):
		if n != shore and not _g.neighbors(shore).has(n):
			assert_eq(crew._shore_ground(n), "mud")
			break
	var u: Dictionary = crew.spawn("scoopie", 0, c, 100)
	u.mode = "work"
	u.job = c
	crew._t = 600
	crew._check_rescue()
	assert_true(crew.rescue.is_empty())
	crew.spawn("scoopie", 0, 100, 100)
	crew._t += 31
	crew._check_rescue()
	assert_true(is_same(crew.rescue, u))
	crew.order(u, c)
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.crew = crew
	cmd.surface = w.surface
	cmd.grid = _g
	assert_eq(cmd.count_now()[1], 1)
	assert_true(CommandOverlay.card_lines(cmd).any(func(row: Dictionary) -> bool: return row.text == tr("1 stuck · Walk to Help")))
	assert_eq(CrewTalk.state(crew, u), CrewTalk.HELP)
	assert_eq(u.job, -1)
	crew.tick(1)
	assert_eq(u.mode, "idle")
	var saved := GameState.stats.duplicate(true)
	w.lumi.global_position = w.surface.ground(_g.centers[c])
	crew._check_rescue()
	crew._check_rescue()
	assert_true(crew.rescue.is_empty())
	assert_eq(cmd.count_now()[1], 2)
	assert_eq(float(GameState.stats.get("robots_rescued", 0)), float(saved.get("robots_rescued", 0)) + 1)
	w.lumi.global_position = w.surface.ground(_g.centers[100])
	u.mode = "work"
	u.job = c
	crew._check_rescue()
	assert_true(crew.rescue.is_empty())
	crew._t += 1201
	crew._check_rescue()
	assert_true(is_same(crew.rescue, u))
	crew._t += 241
	crew._check_rescue()
	assert_true(crew.rescue.is_empty())
	assert_eq(cmd.count_now()[1], 2)
	assert_eq(float(GameState.stats.get("robots_rescued", 0)), float(saved.get("robots_rescued", 0)) + 1)
	GameState.stats = saved


## The robot's words stood across the robot itself, on the key prompt's line.
func test_a_robots_words_are_never_over_it_or_over_lumi() -> void:
	var view := Vector2(1920, 1080)
	var box := Vector2(300, 90)
	var bot_px := Rect2(0, 0, 150, 170)
	var lumi := Rect2(860, 480, 200, 260)
	for x: int in range(-60, 1960, 70):
		for y: int in range(200, 800, 60):
			bot_px.position = Vector2(x, y)
			var at: Vector2 = BotSpeech.spot(bot_px, lumi, box, view)
			if at.x < 0.0:
				continue
			var r := Rect2(at, box)
			assert_false(r.intersects(lumi), "over Lumi with the robot at %d, %d" % [x, y])
			assert_false(r.intersects(bot_px), "over the robot at %d, %d" % [x, y])
			assert_true(Rect2(Vector2.ZERO, view).encloses(r), "on the screen")
	bot_px.position = Vector2(500, 500)
	assert_lt(BotSpeech.spot(bot_px, lumi, box, view).y, 500.0 - 90.0, "with room it is over the robot's head")


class HiccupWorld extends Node3D:
	var patch: Node3D
	var fleet: SphereFleet
	var interactables: Interactables
	var launching: bool = false


## [late] The hiccup looked for Robot nodes, and a round planet's crew has none, so all 108 events in the
## logged full games were rain. The robot stands still until Lumi presses {interact}, then works again.
func test_a_robot_with_the_hiccups_waits_for_lumi_and_then_works_again() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var u: Dictionary = crew.spawn("scoopie", 0, _g.cells_around(100, 3)[30])
	_run(crew, 8.0)
	assert_ne(u["bot"], null)
	var world := HiccupWorld.new()
	add_child_autofree(world)
	world.patch = w["lumi"]
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	world.fleet = SphereFleet.new()
	world.fleet.crew = crew
	autofree(world.fleet)
	var ev := WorldEvents.new()
	ev.world = world
	world.add_child(ev)
	ev.set_process(false)
	var town := Bellford.inst
	Bellford.inst = null
	var flags := GameState.flags.duplicate(true)
	assert_true(ev.start("robot_hiccup"), "a round planet's robot can have the hiccups")
	assert_true(crew.waits(u))
	var at: Vector3 = crew.unit_dir(u)
	_run(crew, 10.0)
	assert_lt(crew.unit_dir(u).angle_to(at) * _g.radius_m, 0.5, "it stands still")
	ev._process(0.1)
	ev._update_active(0.1)
	var rv: RobotVisual = (u["bot"] as SphereBot).visual as RobotVisual
	if rv != null:  # on Rime the diamond stood in the "!": the snow lifts the robot and its sign
		var flat: float = float(ev.active["over_m"]) - rv._floor_up
		rv._floor_up = 0.4
		ev._place_hiccup()
		assert_almost_eq(float(ev.active["over_m"]), flat + 0.4, 0.001, "the diamond goes up with the snow")
		rv._floor_up = 0.0
	(w["lumi"] as Node3D).global_position = ev.active["pos"]
	assert_false(world.interactables.nearest(ev.active["pos"]).is_empty(), "Lumi can help it there")
	var parts: float = GameState.get_currency("parts").to_float()
	ev._fix_hiccup()
	assert_gt(GameState.get_currency("parts").to_float(), parts, "it pays")
	assert_true(ev.active.is_empty())
	assert_false(crew.waits(u))
	assert_true(world.interactables.nearest(world.patch.global_position).is_empty(), "the spot is gone")
	_run(crew, 20.0)
	assert_gt(crew.unit_dir(u).angle_to(at) * _g.radius_m + float(u["log"]["junk"]), 0.5, "back to work")
	GameState.flags = flags
	Bellford.inst = town

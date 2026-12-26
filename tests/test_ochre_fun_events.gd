extends GutTest
## When, which and where of Ochre's own events (planet/planets/ochre/fun/ochre_fun_events.gd) on a small
## clean globe. How they look is played with --ochre-fun=events (tools/ochre_fun_preview.gd).

const Events: GDScript = preload("res://planet/planets/ochre/fun/ochre_fun_events.gd")


class Fun extends OchreFun:
	var is_quiet: bool = true
	func quiet() -> bool:
		return is_quiet


class World extends Node3D:
	var field: SphereField
	var interactables: Interactables
	var sky_director: SkyDirector
	var fleet: SphereFleet
	var events: WorldEvents
	var wren: Wren


var _old: Array
var world: World
var fun: Fun
var part: OchreFunPart
var lumi: Node3D


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	world = World.new()
	add_child_autofree(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	lumi = Node3D.new()
	world.add_child(lumi)
	var grid := SphereGrid.for_freq(40, 20.0)
	var terrain := SphereTerrain.new(grid)
	terrain.set_noise(0.0, 0.001, 0.0, 0.01)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	var land := OchreHinter.new()
	world.add_child(land)
	var hubs: Array[Vector3] = [Vector3.UP, Vector3.RIGHT]
	land.setup(grid, terrain, cells, hubs, 4471, null)
	land._finish_plan()
	land.set_process(false)
	land.focus = lumi
	lumi.global_position = terrain.ground(Vector3(0.0, 1.0, 0.5).normalized())
	var moments := OchreMoments.new()
	world.add_child(moments)
	moments.land = land
	moments.world = world
	moments.set_process(false)
	fun = Fun.new()
	world.add_child(fun)
	fun.land = land
	fun.world = world
	fun.moments = moments
	fun.clock = 1000.0
	part = Events.new()
	fun.add_part("events", part)
	part.plan()


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _let_pass(s: float, free: bool = true) -> void:
	for i: int in int(s):
		part.tick(1.0, lumi.global_position, free)


func _again() -> void:
	part.queue_free()
	fun.parts.clear()
	part = Events.new()
	fun.add_part("events", part)
	part.plan()


func test_every_event_says_what_it_needs() -> void:
	for kind: String in Events.KINDS:
		var a: Dictionary = Events.about(kind)
		for key: String in ["secs", "near", "clear", "day", "robots"]:
			assert_true(a.has(key), "%s: %s" % [kind, key])
		assert_between(float(a["secs"]), 20.0, 60.0, kind)
		assert_lte((a["near"] as Vector2).x, (a["near"] as Vector2).y, kind)
	assert_eq(Events.about("rain"), {}, "no row, no event")


## The game's own events (systems/events.gd) must never pick one, on no planet: it cannot play them.
func test_the_rows_are_only_for_ochre_and_pay_nothing() -> void:
	var was: String = PlanetCfg.current
	for planet: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		PlanetCfg.current = planet
		var can: Dictionary = WorldEvents.eligible_ids({"junk_hexes": 30, "planted": 40, "robots": 9, "max_hex_level": 5})
		for kind: String in Events.KINDS:
			assert_false(can["ochre_" + kind], "%s on %s" % [kind, planet])
	PlanetCfg.current = was
	var n: int = 0
	for row: Dictionary in WorldEvents.defs():
		if str(row["id"]).begins_with("ochre_"):
			n += 1
			assert_true(Events.KINDS.has(str(row["id"]).trim_prefix("ochre_")), str(row["id"]))
			assert_eq(str(row["planet"]), "ochre")
			assert_false(row.has("reward"), "%s pays nothing" % row["id"])
	assert_eq(n, Events.KINDS.size())


func test_a_race_ends_a_running_one_at_once() -> void:
	assert_true(part.begin("siren"))
	part.cut()
	assert_null(part.running)
	assert_eq(fun.holder, "")
	assert_eq(world.interactables.count(), 0)


## Nothing that ends in cubes or parts, whichever way it is played.
func test_no_event_pays() -> void:
	var before: String = JSON.stringify(GameState.currencies) + str(GameState.parts)
	for kind: String in Events.KINDS:
		fun.holder = ""
		if part.begin(kind, true):
			var ev: Node3D = part.running
			ev.set_process(false)
			ev.call("join")
			ev.call("finish")
	assert_eq(JSON.stringify(GameState.currencies) + str(GameState.parts), before)


func test_the_gap_is_eight_to_twelve_minutes() -> void:
	assert_eq(Events.next_wait(0.0), 480.0)
	assert_eq(Events.next_wait(1.0), 720.0)
	assert_eq(Events.next_wait(7.0), 720.0)


func test_least_seen_first_and_never_twice_running() -> void:
	var can: Array[String] = ["siren", "wheel", "kite"]
	for i: int in 20:
		var o: Array[String] = Events.order(can, {"siren": 2.0, "wheel": 1.0, "kite": 0.0}, ["kite", "wheel"], i / 20.0)
		assert_eq(o, ["siren", "kite", "wheel"] as Array[String], "the last two come at the end")
	assert_eq(Events.order(["wheel"] as Array[String], {}, ["wheel"], 0.4), ["wheel"] as Array[String], "the only one may repeat")
	assert_eq(Events.order(can, {"siren": 1}, [], 0.2)[2], "siren")


func test_nothing_before_the_wait_is_over_and_one_after_it() -> void:
	_let_pass(200)
	assert_null(part.running)
	_let_pass(75)
	assert_not_null(part.running, "a wheel, a siren: without sun or robots")
	assert_true(str(part.state()["last"][0]) in ["siren", "wheel"])
	assert_between(float(part.state()["wait"]), 480.0, 720.0)
	assert_eq(fun.holder, "events")


func test_time_behind_a_screen_does_not_count_and_a_running_event_waits() -> void:
	_let_pass(600, false)
	assert_null(part.running)
	assert_true(part.begin("siren"))
	part.tick(0.3, lumi.global_position, false)
	assert_false(part.running.is_processing())
	part.tick(0.3, lumi.global_position, true)
	assert_true(part.running.is_processing())


func test_not_over_somebody_talking_or_another_surprise() -> void:
	fun.is_quiet = false
	assert_false(part.begin("siren"))
	fun.is_quiet = true
	fun.holder = "finds"
	assert_false(part.begin("siren"))
	assert_false((part.state().get("seen", {}) as Dictionary).has("siren"), "not counted as seen")


func test_it_stands_near_him_off_the_yards_and_facing_him() -> void:
	var xf: Variant = part.find_place(Vector2(6.0, 11.0), 2.0)
	assert_true(xf is Transform3D)
	var t: Transform3D = xf
	assert_between(t.origin.distance_to(lumi.global_position), 5.0, 12.0)
	assert_gt(t.basis.z.dot((lumi.global_position - t.origin).normalized()), 0.9)
	lumi.global_position = fun.land.terrain.ground(Vector3.UP)
	assert_null(part.find_place(Vector2(6.0, 11.0), 2.0), "not on a base's yard")


func test_the_siren_counts_waits_for_him_and_clears_away() -> void:
	assert_true(part.begin("siren"))
	var ev: Node3D = part.running
	ev.set_process(false)
	for i: int in 80:
		ev._process(0.1)
	var tin: Vector3 = ev.get("_tin")
	lumi.global_position = tin
	var n: int = ev.get("_n")
	for i: int in 60:
		ev._process(0.1)
	assert_eq(ev.get("_n"), n, "it does not count while he stands on the charge")
	lumi.global_position = tin + ev.global_basis.z * 6.0
	for i: int in 500:
		if ev.get("over"):
			break
		ev._process(0.1)
	assert_true(ev.get("over"))
	assert_null(part.running)
	assert_eq(fun.holder, "")
	assert_eq(world.interactables.count(), 0, "its prompt is gone")


func test_the_wheel_stops_for_him_then_lies_down() -> void:
	assert_true(part.begin("wheel"))
	var ev: Node3D = part.running
	ev.set_process(false)
	var w: Dictionary = (ev.get("_wheels") as Array)[0]
	lumi.global_position = ev.call("_at", 18.0)
	var nearest: float = INF
	for i: int in 900:
		if ev.get("over"):
			break
		ev._process(0.1)
		if float(w["down"]) < 0.0 and float(w["side"]) < 1.5:
			nearest = minf(nearest, (w["node"] as Node3D).global_position.distance_to(lumi.global_position + lumi.global_position.normalized() * 1.5))
	assert_gt(nearest, 1.6, "it never rolls over him")
	assert_gt(float(w["wait"]), 5.0, "it waited")
	assert_true(ev.get("over"))
	assert_true(is_instance_valid(ev) and not ev.is_queued_for_deletion(), "it lies there")
	lumi.global_position = fun.land.terrain.ground(Vector3.BACK)
	part.tick(0.3, lumi.global_position, true)
	assert_true(ev.is_queued_for_deletion(), "until he is far away")


func test_robots_go_on_when_the_whistle_is_cut_short() -> void:
	var ev: Node3D = Events.script_of("whistle").new()
	add_child_autofree(ev)
	var bot := SphereBot.new()
	add_child_autofree(bot)
	bot.set_process(false)
	(ev.get("_held") as Array).append({"bot": bot, "lag": 0.0})
	ev.call("stop")
	assert_true(bot.is_processing())


func test_every_event_can_end_at_any_moment() -> void:
	for kind: String in Events.KINDS:
		for steps: int in [1, 60, 130]:
			fun.holder = ""
			if not part.begin(kind, true):
				fail_test("%s did not start" % kind)
				continue
			var ev: Node3D = part.running
			ev.set_process(false)
			for i: int in steps:
				if not ev.get("over"):
					ev._process(0.1)
			ev.call("finish")
			assert_null(part.running, kind)
			assert_eq(world.interactables.count(), 0, kind)


func test_the_wait_survives_a_save_and_a_load() -> void:
	part.state()["wait"] = 333.0
	part.state()["seen"] = {"kite": 2}
	part.state()["last"] = ["kite"]
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	_again()
	assert_eq(float(part.state()["wait"]), 333.0)
	assert_eq(int(part.state()["seen"]["kite"]), 2)
	part.state()["wait"] = 0.5
	_again()
	assert_eq(float(part.state()["wait"]), 70.0, "never right after a load")


func test_an_old_save_has_nothing_and_starts_calmly() -> void:
	GameState.flags = {}
	_again()
	assert_eq(float(part.state()["wait"]), Events.FIRST_S)

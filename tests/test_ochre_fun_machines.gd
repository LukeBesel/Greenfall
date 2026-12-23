extends GutTest
## What Ochre's machines answer to, and how seldom (planet/planets/ochre/fun/ochre_fun_machines.gd).
## How it looks is played with --ochre-fun=machines (tools/ochre_fun_preview.gd).

const Machines: GDScript = preload("res://planet/planets/ochre/fun/ochre_fun_machines.gd")


class Fun extends OchreFun:
	var is_quiet: bool = true
	func _process(_dt: float) -> void:
		pass
	func quiet() -> bool:
		return is_quiet


class World extends Node3D:
	var patch: Patch
	var field: SphereField


var _old: Array
var fun: Fun
var part: OchreFunPart
var lumi: Node3D


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {"time_played": 5000.0}
	var world := World.new()
	add_child_autofree(world)
	lumi = Node3D.new()
	world.add_child(lumi)
	lumi.global_position = Vector3.UP * 100.0
	fun = Fun.new()
	world.add_child(fun)
	fun.world = world
	fun.moments = OchreMoments.new()
	world.add_child(fun.moments)
	fun.moments.set_process(false)
	fun.moments.world = world
	fun.moments.land = OchreHinter.new()
	world.add_child(fun.moments.land)
	fun.moments.land.set_process(false)
	fun.moments.land.focus = lumi
	part = Machines.new()
	fun.add_part("machines", part)
	part.plan()
	part.set("_gap", 0.0)


func after_each() -> void:
	part.end_act()
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _machine(key: String, node: Node3D = null) -> Dictionary:
	return {"key": key, "site": 2, "node": node, "at": Vector3.UP * 100.0, "r": 1.5, "up": Vector3.UP, "front": Vector3.BACK}


func test_every_answer_has_an_act_and_a_long_pause() -> void:
	for act: String in Machines.ANSWERS:
		var a: Array = Machines.ANSWERS[act]
		assert_true(part.has_method("act_" + act), act)
		assert_eq(Machines.act_for(a[0], a[1]), act)
		assert_between(float(a[2]), 0.1, 1.0, act)
	assert_eq(Machines.act_for("bench", "load"), "")


func test_every_machine_has_one_to_three() -> void:
	var n: Dictionary = {}
	for act: String in Machines.ANSWERS:
		n[Machines.ANSWERS[act][0]] = int(n.get(Machines.ANSWERS[act][0], 0)) + 1
	for key: String in n:
		assert_between(int(n[key]), 1, 3, key)


func test_it_answers_once_and_then_rests() -> void:
	assert_true(part.answer("bump", _machine("locker")))
	assert_false(part.answer("bump", _machine("bench")), "one at a time")
	part.end_act()
	assert_false(part.answer("bump", _machine("bench")), "a pause after any other")
	part.set("_gap", 0.0)
	assert_false(part.answer("bump", _machine("locker")), "its own pause")
	GameState.stats["time_played"] = 5000.0 + 241.0
	assert_true(part.answer("bump", _machine("locker")))


func test_not_behind_a_screen_or_over_a_surprise() -> void:
	fun.is_quiet = false
	assert_false(part.answer("bump", _machine("locker")))
	fun.is_quiet = true
	fun.holder = "events"
	assert_false(part.answer("bump", _machine("locker")))
	fun.holder = ""
	assert_true(part.answer("bump", _machine("locker")))
	part.tick(0.3, lumi.global_position, false)
	assert_eq((part.get("_stage") as Node).process_mode, Node.PROCESS_MODE_DISABLED, "a running one waits")


func test_a_landmark_gets_its_own_pace_back() -> void:
	var rotor: OchreMotion = OchreMotion.spinner(Vector3.UP, 0.32)
	add_child_autofree(rotor)
	part.play("pump_hello", _machine("pump", rotor))
	await wait_seconds(0.5)
	assert_gt(rotor.speed, 0.33)
	part.end_act()
	assert_almost_eq(rotor.speed, 0.32, 0.0001)


func test_the_mirrors_go_back_to_the_tower() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 1
	var field: OchreMotion = OchreMotion.tracker(mm, PackedVector3Array([Vector3(5, 3, 0)]), Vector3(0, 25, 0))
	add_child_autofree(field)
	part.play("mirrors_look", _machine("mirrors", field))
	await wait_seconds(0.6)
	assert_ne(field.aim, Vector3(0, 25, 0))
	part.end_act()
	assert_eq(field.aim, Vector3(0, 25, 0))


func test_an_answer_survives_its_machine_being_rebuilt() -> void:
	var rotor: OchreMotion = OchreMotion.spinner(Vector3.UP, 0.32)
	add_child(rotor)
	part.play("mast_hello", _machine("mast", rotor))
	rotor.free()
	await wait_seconds(0.3)
	part.end_act()
	assert_true((part.get("_undo") as Array).is_empty())


func test_bumping_needs_the_machine_in_front() -> void:
	var list: Array[Dictionary] = [_machine("bench")]
	var at := Vector3(0, 100.0, 2.4)
	assert_eq(str(Machines.in_front(list, at, Vector3.FORWARD).get("key", "")), "bench")
	assert_true(Machines.in_front(list, at, Vector3.BACK).is_empty())
	assert_true(Machines.in_front(list, Vector3(0, 100, 9), Vector3.FORWARD).is_empty())


func test_a_save_keeps_the_counts_and_pauses() -> void:
	part.state()["visits"]["2"] = 41
	part.state()["next"]["bin_burp"] = 9000.0
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	part.plan()
	assert_eq(int(part.state()["visits"]["2"]), 41)
	assert_false(part.may("bin_burp", 0.0))
	assert_true(part.may("bench_spanner", 0.0))


func test_an_old_save_has_everything_it_needs() -> void:
	GameState.flags = {"ochre_fun": {"machines": {}}}
	part.plan()
	for k: String in ["next", "seen", "visits", "said"]:
		assert_true(part.state()[k] is Dictionary, k)

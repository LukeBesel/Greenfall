extends "res://tests/support/late_model.gd"
## The models of Anvil's late works (planet/late/anvil/): the first and the last stage stand on the ground, are whole
## and light enough, and are gone when the game frees them (tests/support/late_model.gd).

const PLANET := "anvil"


func test_every_work_has_its_test() -> void:
	_all_named(PLANET, ["great_orrery", "hanging_gardens", "long_wire"])


func test_the_great_orrery() -> void:
	await _prove(PLANET, "great_orrery")


func test_the_hanging_gardens() -> void:
	await _prove(PLANET, "hanging_gardens")


func test_the_long_wire() -> void:
	await _prove(PLANET, "long_wire")


func test_the_long_wires_ride() -> void:
	await _prove_ride(PLANET, "long_wire")


func test_the_great_orrerys_planets_go_round() -> void:
	var root: Node3D = _raise(PLANET, "great_orrery", _stages(PLANET, "great_orrery"), true)
	if root == null:
		return
	var turning: Array = root.get("turning")
	assert_gt(turning.size(), 0, "arms and moons turn")
	root.call("_process", 0.0)
	var before: Array[float] = []
	for d: Dictionary in turning:
		before.append((d["node"] as Node3D).rotation.y)
	root.call("_process", 1.0)
	for i: int in turning.size():
		var n := turning[i]["node"] as Node3D
		assert_between(absf(angle_difference(before[i], n.rotation.y)), 0.0005, 2.0, "%s in one second" % n.name)


func test_the_hanging_gardens_fan_turns_on_its_axle() -> void:
	var root: Node3D = _raise(PLANET, "hanging_gardens", _stages(PLANET, "hanging_gardens"), true)
	if root == null:
		return
	var fan := root.get("fan") as Node3D
	assert_not_null(fan, "the last stage has the big fan")
	if fan == null:
		return
	var was: Transform3D = fan.transform
	root.call("_process", 1.0)
	assert_between(was.basis.x.angle_to(fan.transform.basis.x), 0.1, 1.0, "slowly round")
	assert_lt(was.basis.z.angle_to(fan.transform.basis.z), 0.001, "round its axle")
	assert_eq(fan.transform.origin, was.origin, "and stays where it hangs")

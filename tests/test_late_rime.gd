extends "res://tests/support/late_model.gd"
## The models of Rime's late works (planet/late/rime/): the first and the last stage stand on the ground, are whole and
## light enough, and are gone when the game frees them (tests/support/late_model.gd).

const PLANET := "rime"


func test_every_work_has_its_test() -> void:
	_all_named(PLANET, ["winter_wheel", "bath_house", "ice_run"])


func test_the_winter_wheel() -> void:
	await _prove(PLANET, "winter_wheel")


func test_the_warm_house() -> void:
	await _prove(PLANET, "bath_house")


func test_the_ice_run() -> void:
	await _prove(PLANET, "ice_run")


func test_the_ice_runs_ride() -> void:
	await _prove_ride(PLANET, "ice_run")


func test_the_winter_wheel_turns_in_one_piece() -> void:
	var root: Node3D = _raise(PLANET, "winter_wheel", _stages(PLANET, "winter_wheel"), true)
	if root == null:
		return
	var parts: Array = root.get("spin")
	assert_gt(parts.size(), 0, "something turns round the spindle")
	var before: float = root.get("angle")
	root.call("_process", 10.0)
	var after: float = root.get("angle")
	assert_between(after - before, 0.05, 1.0, "slowly")
	for n: Node3D in parts:
		assert_almost_eq(angle_difference(n.rotation.z, -after), 0.0, 0.001, "%s turns with the rest" % n.name)

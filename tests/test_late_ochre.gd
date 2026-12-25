extends "res://tests/support/late_model.gd"
## The models of Ochre's late works (planet/late/ochre/): the first and the last stage stand on the ground, are whole
## and light enough, and are gone when the game frees them (tests/support/late_model.gd).

const PLANET := "ochre"


func test_every_work_has_its_test() -> void:
	_all_named(PLANET, ["night_sun", "palm_house", "long_slide"])


func test_the_night_sun() -> void:
	await _prove(PLANET, "night_sun")


func test_the_palm_house() -> void:
	await _prove(PLANET, "palm_house")


func test_the_long_slide() -> void:
	await _prove(PLANET, "long_slide")


func test_the_long_slides_ride() -> void:
	await _prove_ride(PLANET, "long_slide")


func test_the_night_suns_lift_runs_between_its_ends() -> void:
	var root: Node3D = _raise(PLANET, "night_sun", 4, true)
	if root == null:
		return
	var lift := root.get("lift") as Node3D
	var ends: Vector2 = root.get("lift_y")
	assert_not_null(lift, "the tower has a lift")
	if lift == null:
		return
	var least: float = INF
	var most: float = -INF
	for i: int in 160:  # 80 seconds
		root.call("_process", 0.5)
		least = minf(least, lift.position.y)
		most = maxf(most, lift.position.y)
	assert_gt(most - least, 5.0, "it runs by itself")
	assert_gt(least, ends.x - 0.01, "never under its lowest stop")
	assert_lt(most, ends.y + 0.01, "never over the gallery")
	root.set("lift_hold", 30.0)
	root.call("_process", 0.1)
	assert_almost_eq(lift.position.y, 30.0, 0.001, "and stays where it is held")


func test_the_palm_houses_lamplight_is_there_at_night_only() -> void:
	var root: Node3D = _raise(PLANET, "palm_house", _stages(PLANET, "palm_house"), true)
	if root == null:
		return
	var panes: Array = root.get("night_only")
	assert_gt(panes.size(), 0, "panes with the lamplight behind them")
	for k: float in [1.0, 0.0, 1.0]:
		root.call("set_night", k)
		for g: GeometryInstance3D in panes:
			assert_eq(g.visible, k > 0.5, "%s at night %.0f" % [g.name, k])

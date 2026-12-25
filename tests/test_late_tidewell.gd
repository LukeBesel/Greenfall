extends "res://tests/support/late_model.gd"
## The models of Tidewell's late works (planet/late/tidewell/): the first and the last stage stand on the ground, are
## whole and light enough, and are gone when the game frees them (tests/support/late_model.gd).

const PLANET := "tidewell"


func test_every_work_has_its_test() -> void:
	_all_named(PLANET, ["rain_tree", "reef_hall", "kite_flight"])


func test_the_rain_tree() -> void:
	await _prove(PLANET, "rain_tree")


func test_the_reef_hall() -> void:
	await _prove(PLANET, "reef_hall")


func test_the_kite_flight() -> void:
	await _prove(PLANET, "kite_flight")


func test_the_kite_flights_ride() -> void:
	await _prove_ride(PLANET, "kite_flight")


func test_the_glider_stays_on_the_landing_deck_until_the_next_flight() -> void:
	var root: Node3D = _raise(PLANET, "kite_flight", 1, true)
	if root == null:
		return
	var landed := root.get("landed") as Node3D
	var line: Curve3D = root.call("ride_path")
	var long: float = line.get_baked_length()
	assert_false(landed.visible, "nobody has flown yet")
	for flight: int in 2:
		root.call("ride_at", 0.0, 9.5, true)
		assert_false(landed.visible, "flight %d: the deck is free" % flight)
		root.call("ride_at", long, 0.0, false)
		for i: int in 20:
			root.call("_process", 0.1)
		assert_true(landed.visible, "flight %d: the glider stands where he got off" % flight)
		assert_lt(landed.position.distance_to(line.sample_baked(long)), 2.0, "flight %d: rolled back a little" % flight)

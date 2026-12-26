extends "res://tests/support/tidewell_fun_game.gd"
## Two of Tidewell's small surprises: what drifts past the islands (fun_drift.gd) and what the water
## robots haul up (fun_catch.gd). Each is played on the real planet with a save in the middle; its own
## demo() has the checks.

const Drift := preload("res://planet/planets/tidewell/fun_drift.gd")
const Catch := preload("res://planet/planets/tidewell/fun_catch.gd")
const Sea := preload("res://planet/planets/tidewell/fun_drift_sea.gd")
const Acts := preload("res://planet/planets/tidewell/fun_drift_acts.gd")


func test_both_are_in_the_game() -> void:
	assert_has(Fun.switched_on(), "drift")
	assert_has(Fun.switched_on(), "catch")


func test_every_kind_has_its_numbers_words_and_looks() -> void:
	var drift := Drift.new()
	var props: Array = (Drift.Props as GDScript).get_script_method_list().map(func(m: Dictionary) -> String: return m["name"])
	var acts: Array = Acts.get_script_method_list().map(func(m: Dictionary) -> String: return m["name"])
	assert_eq(drift.kinds().size(), 10)
	for row: Dictionary in drift.cfg["kinds"]:
		var id: String = row["id"]
		assert_has(props, id, "%s has a model" % id)
		assert_has(acts, "_use_" + id, "%s answers E" % id)
		assert_has(["lumi", "juno"], row["who"], id)
		for key: String in ["line", "use"]:
			assert_ne(str(row.get(key, "")), "", "%s %s" % [id, key])
	drift.free()


## Nothing floats before the mail boat, and nothing gets out of the way of one that lies still.
func test_what_floats_clears_the_way_of_a_boat() -> void:
	var boat := Vector3.UP * 500.0
	var ahead := Vector3(0.0, 0.0, -8.0)
	assert_true(Sea.in_the_way(boat, ahead, boat + Vector3(0, 0, -25)), "ahead of it")
	assert_true(Sea.in_the_way(boat, ahead, boat + Vector3(6, 0, 3)), "right beside it")
	assert_false(Sea.in_the_way(boat, ahead, boat + Vector3(0, 0, 25)), "behind it")
	assert_false(Sea.in_the_way(boat, ahead, boat + Vector3(30, 0, -20)), "well to the side")
	assert_false(Sea.in_the_way(boat, Vector3.ZERO, boat + Vector3(0, 0, -5)), "it lies still")


func test_things_drift_past_and_the_clock_goes_on_after_a_load() -> void:
	if not await _begin():
		return
	assert_true((await _play("drift", false)).saved, "saved")
	await _quit_and_continue()
	await _play("drift", true)


func test_a_robot_hauls_up_a_find_and_the_shelf_fills() -> void:
	if not await _begin():
		return
	assert_true((await _play("catch", false)).saved, "saved with one on the shelf and one on the shore")
	await _quit_and_continue()
	await _play("catch", true)

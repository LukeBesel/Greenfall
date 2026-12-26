extends "res://tests/support/tidewell_fun_game.gd"
## Two of Tidewell's small surprises: what drifts past the islands (fun_drift.gd) and what the water
## robots haul up (fun_catch.gd). Each is played on the real planet with a save in the middle; its own
## demo() has the checks.

const Drift := preload("res://planet/planets/tidewell/fun_drift.gd")
const Catch := preload("res://planet/planets/tidewell/fun_catch.gd")
const Sea := preload("res://planet/planets/tidewell/fun_drift_sea.gd")


func test_both_are_in_the_game() -> void:
	assert_has(Fun.switched_on(), "drift")
	assert_has(Fun.switched_on(), "catch")


func test_every_kind_has_its_numbers_words_and_looks() -> void:
	var drift := Drift.new()
	var props: Array = (load("res://planet/planets/tidewell/fun_drift_props.gd") as GDScript).get_script_method_list().map(func(m: Dictionary) -> String: return m["name"])
	var acts: Array = (load("res://planet/planets/tidewell/fun_drift_acts.gd") as GDScript).get_script_method_list().map(func(m: Dictionary) -> String: return m["name"])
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


## The old save's map has little sea: Tern Rocks (9) lies in the middle of what there is.
func test_things_drift_past_and_the_clock_goes_on_after_a_load() -> void:
	if not await _begin():
		return
	DevHooks.args["drift-site"] = "9"
	assert_true((await _play("drift", false)).saved, "saved")
	await _quit_and_continue()
	await _play("drift", true)


## Every find is somewhere: still in the sea, on a shore or on the shelf, never in two places. (The robot,
## the shore and the shelf are played by --tw-fun=catch: this save has no sea beside its home island.)
func test_every_find_has_one_place() -> void:
	var was: Variant = GameState.flags.get(Fun.STATE)
	GameState.flags.erase(Fun.STATE)
	var part := Catch.new()
	part.id = "catch"
	add_child_autofree(part)
	assert_eq(part._left_over().size(), 14)
	part.waits().append({"id": "tuba", "site": 3.0, "at": [1.0, 2.0, 3.0]})  # as a loaded save has it
	part.on_shelf().append("plug")
	assert_eq(part._left_over().size(), 12)
	assert_does_not_have(part._left_over(), "tuba")
	assert_does_not_have(part._left_over(), "plug")
	assert_eq(part._wait_here(3)["id"], "tuba")
	assert_true(part._wait_here(4).is_empty())
	assert_false(part.full())
	var second: String = part.label_of("trophy")
	part.mine()["won"] = true
	assert_ne(part.label_of("trophy"), second, "it takes the shelf's first prize badly")
	GameState.flags.erase(Fun.STATE)
	if was != null:
		GameState.flags[Fun.STATE] = was

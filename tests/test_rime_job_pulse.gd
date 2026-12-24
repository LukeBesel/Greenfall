extends GutTest
## The rules of Pipe Bend's own job (planet/planets/rime/jobs/pulse.gd) without the world.

const Job := preload("res://planet/planets/rime/jobs/pulse.gd")
const Props := preload("res://planet/planets/rime/jobs/pulse_props.gd")


func _step() -> Dictionary:
	for e: Dictionary in HubPlan.entries("rime"):
		for s: Dictionary in HubPlan.chain("rime", int(e["site"])):
			if s["do"] == "job" and s["id"] == "pulse":
				return s
	return {}


func test_every_joint_has_its_words() -> void:
	var step: Dictionary = _step()
	assert_eq(int(step.get("count", 0)), 5)
	assert_eq((step["faults"] as Array).size(), 5)
	for f: Dictionary in step["faults"]:
		for key: String in ["text", "prompt"]:
			assert_ne(str(f.get(key, "")), "", "%s %s" % [f["id"], key])
		assert_lt(str(f["lines"][0]).length(), 90, str(f["id"]))
	for k: Array in [[Job.PLUG, "text_1"], [Job.FLANGE, "hint"], [Job.COLLAR_, "text_1"], [Job.COLLAR_, "label"],
			[Job.GATE, "text_1"], [Job.GATE, "caption"], [Job.GATE, "hint"], [Job.GATE, "label"], [Job.JACKS, "hint"]]:
		assert_true((step["faults"][k[0]] as Dictionary).has(k[1]), "%s" % [k])
	for key: String in ["follow", "lever", "finish"]:
		assert_true(step.has(key), key)


## From any first bolt, and any first bolt of the later pairs, all six get tight.
func test_bolts_can_always_be_finished() -> void:
	for a: int in 6:
		var tight: Array = [float(a)]  # as a loaded save has them
		assert_false(Job.bolt_fits(tight, (a + 1) % 6), "not the neighbour")
		assert_false(Job.bolt_fits(tight, a), "not twice")
		assert_true(Job.bolt_fits(tight, (a + 3) % 6), "straight across")
		while tight.size() < 6:
			var k: int = Job.next_bolt(tight)
			assert_gt(k, -1)
			tight.append(k)
		assert_eq(Job.next_bolt(tight), -1)


func test_jacks_take_turns() -> void:
	assert_true(Job.jack_fits([1.0, 0.0], 0))
	assert_false(Job.jack_fits([2.0, 0.0], 0), "too far ahead")
	assert_false(Job.jack_fits([4, 4], 0), "level")
	# Whatever order they are wound in, one of the two can always go on.
	for a: int in 5:
		for b: int in 5:
			if absi(a - b) <= 2 and a + b < 8:
				assert_true(Job.jack_fits([a, b], 0) or Job.jack_fits([a, b], 1), "%d %d" % [a, b])


func test_wheel_gives_a_little_more_each_time() -> void:
	for k: int in Job.KNOCKS - 1:
		assert_gt(Job.wheel_play(k + 1), Job.wheel_play(k))


func test_lengths_along_a_pipe() -> void:
	var pts: PackedVector3Array = Props.rounded([Vector3.ZERO, Vector3(10, 0, 0), Vector3(10, 0, 10)], 1.0)
	var lens: PackedFloat32Array = Props.lengths(pts)
	assert_between(lens[-1], 18.0, 20.0)
	assert_almost_eq(Props.along(pts, lens, Vector3(4, 0.3, 0)), 4.0, 0.01)
	assert_almost_eq(Props.point_at(pts, lens, 4.0).x, 4.0, 0.01)
	var frost: ArrayMesh = Props.jacket(pts, 5.0, func(_s: float) -> float: return 0.5, 10, 1, 1.0, func(_s: float) -> float: return 0.1)
	var arr: Array = frost.surface_get_arrays(0)
	assert_eq((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), (arr[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).size())


## A quit in the half second between the last bolt or notch and the mended joint.
func test_a_joint_with_all_in_its_place_is_mended_on_the_next_visit() -> void:
	for c: Array in [[{"mended": 1.0, "bolts": [0.0, 3.0, 1.0, 4.0, 2.0, 5.0]}, 2], [{"mended": 1, "bolts": [0, 3, 1, 4, 2]}, 1],
			[{"mended": 4.0, "jacks": [4.0, 4.0]}, 5], [{"mended": 4, "jacks": [4, 3]}, 4], [{"mended": 4}, 4], [{"mended": 0, "bolts": []}, 0], [{}, 0]]:
		Job._settle(c[0])
		assert_eq(int((c[0] as Dictionary).get("mended", 0)), c[1], "%s" % [c[0]])

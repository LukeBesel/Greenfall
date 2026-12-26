extends "res://tests/support/late_model.gd"
## The models of Rime's late works (planet/late/rime/): the first and the last stage stand on the ground, are whole and
## light enough, and are gone when the game frees them (tests/support/late_model.gd).

const PLANET := "rime"
const IceRun := preload("res://planet/late/rime/ice_run.gd")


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


## The last straight opens onto the deck. Check the actual collider against the visible
## ice at the same cross section on High and Low, on both sides of the sled.
func test_the_ice_run_has_no_invisible_wall_at_the_landing() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	IceRun._solid(root, 1)
	var solid := root.get_node("Solid") as MeshInstance3D
	var points: PackedVector3Array = solid.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var s: float = 300.0
	while IceRun.Path.frame(s).origin.y > 5.6:
		s += 1.0
	while s + 1.5 <= IceRun.Path.length() - 0.2:
		s += 1.5
	var frame: Transform3D = IceRun.Path.frame(s)
	for k: int in [6, 8]:
		var bed: PackedVector3Array = IceRun.Track._cut(s, k, {})[0]
		for i: int in 5:
			var at: Vector3 = frame * bed[i * (3 if k == 6 else 4)]
			var gap: float = INF
			for v: Vector3 in points:
				gap = minf(gap, at.distance_to(v))
			assert_lt(gap, 0.02, "bed sample %d of 5 at resolution %d" % [i + 1, k])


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

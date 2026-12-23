extends GutTest
## No instance may reach the graphics chip with numbers a vertex shader turns into NaN corners:
## values that are not finite, origins absurdly far away, or a hidden instance with no size under
## a shader that was not checked to survive one (tools/nan_scan.gd, NanScan.SAFE_ZERO).
## Headless judges only the buffers that were written whole (the renderer keeps no others); a rendered
## run judges them all: render.sh NAME -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_nan_corners.gd -gexit

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary


func after_all() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		get_tree().paused = false
		DevHooks.args = _args
		SaveManager.enabled = _was_enabled
		GameState.new_game()


func _slot(xf: Transform3D, custom: Color = Color(0, 0, 0, 0)) -> PackedFloat32Array:
	var b: Basis = xf.basis
	var o: Vector3 = xf.origin
	return PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, custom.r, custom.g, custom.b, custom.a])


func test_the_scan_tells_each_fault_apart() -> void:
	var buf := PackedFloat32Array()
	buf.append_array(_slot(Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 0.4), Vector3(3, 900, -2))))
	buf.append_array(_slot(Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)))
	buf.append_array(_slot(Transform3D(Basis.from_scale(Vector3(1, 0, 1)), Vector3.ONE)))
	buf.append_array(_slot(Transform3D(Basis.IDENTITY, Vector3(NAN, 0, 0))))
	buf.append_array(_slot(Transform3D.IDENTITY, Color(0, INF, 0, 0)))
	buf.append_array(_slot(Transform3D(Basis.IDENTITY, Vector3(0, 4.0e7, 0))))
	buf.append_array(_slot(Transform3D(Basis.IDENTITY, Vector3(NAN, NAN, NAN))))  # past the drawn count: not judged
	var r: Dictionary = NanScan.judge(buf, 16, 6)
	assert_eq(int(r["zero"]), 1, "one instance with no size")
	assert_eq(int(r["singular"]), 1, "one squashed flat")
	assert_eq(int(r["bad"]), 2, "a NaN origin and an infinite custom value")
	assert_eq(int(r["far"]), 1, "one absurdly far away")


func test_a_built_world_sends_no_broken_instances() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or (_world.get("orbit") as SliceOrbit).layers == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for k: int in 60:
		await get_tree().physics_frame
	var rows: Array[Dictionary] = NanScan.scan(_world)
	assert_gt(rows.size(), 50, "the world holds its MultiMeshes (%d)" % rows.size())
	gut.p("read %d of %d MultiMeshes in full" % [NanScan.readable(_world), rows.size()])
	var wrong: PackedStringArray = NanScan.problems(_world)
	assert_eq(wrong.size(), 0, "instances a vertex shader cannot place:\n" + "\n".join(wrong.slice(0, 12)))
	var meshes: PackedStringArray = NanScan.mesh_problems(_world)
	assert_eq(meshes.size(), 0, "meshes with broken bounds:\n" + "\n".join(meshes.slice(0, 12)))

extends GutTest
## [bughunt] The black glass face at Blackglass Cut (planet/planets/anvil/anvil_hubs.gd) is one open
## sheet a step in front of the bank. A trimesh stops a body from its front only: with the facets
## wound the other way Lumi walked in through the glass from the cut, and hung between it and the
## bank with every way and every hop shut.

const R: float = 1840.0
const LENGTH_M: float = 62.0

var _lumi: Patch


func before_each() -> void:
	var face := MeshInstance3D.new()
	face.mesh = AnvilHubs.glass_face_mesh(LENGTH_M, 13.4, -2.3, 1715)  # as the base builds it
	face.position = Vector3(0.0, R, 0.0)
	add_child_autofree(face)
	face.create_trimesh_collision()
	_lumi = Patch.new()
	_lumi.input = FeelProbe.FeelInput.new()
	_lumi.enable_sphere(SphereSurface.new(R), null)
	add_child_autofree(_lumi)
	_lumi.set_physics_process(false)
	await wait_physics_frames(2)


## Walks (and hops) for `secs` toward `way`; returns how far over the line of the glass he is.
func _walk(from: Vector3, way: Vector3, secs: float) -> float:
	var motor: SphereMotor = _lumi.sphere_motor
	motor.place(_lumi, from, way)
	motor.jump_hold = true
	for k: int in int(secs * 120.0):
		motor.step(_lumi, way, 1.0 / 120.0, false, k % 60 == 0)
	return _lumi.global_position.z


func test_every_facet_faces_the_cut() -> void:
	var points: PackedVector3Array = AnvilHubs.glass_face_mesh(LENGTH_M, 13.4, -2.3, 1715).get_faces()
	var wrong: int = 0
	for k: int in range(0, points.size(), 3):
		var out: Vector3 = (points[k + 2] - points[k]).cross(points[k + 1] - points[k])  # Godot winds a front clockwise
		var x: float = absf((points[k].x + points[k + 1].x + points[k + 2].x) / 3.0)
		if x < LENGTH_M * 0.5 - 4.0 and out.normalized().z < -0.2:  # the knee-high ends fold round their edge
			wrong += 1
	assert_gt(points.size(), 100)
	assert_eq(wrong, 0, "facets that turn their back on the cut")


func test_lumi_cannot_walk_in_through_the_glass() -> void:
	for x: float in [-24.0, -18.0, -9.0, -2.0, 4.0, 11.0, 16.0, 24.0]:
		assert_gt(_walk(Vector3(x, R, 4.0), Vector3.FORWARD, 2.0), 0.3, "stopped at the glass at x %.0f" % x)


func test_the_way_out_from_behind_the_glass_is_open() -> void:
	assert_gt(_walk(Vector3(4.0, R, -1.5), Vector3.BACK, 2.0), 3.0, "a save from inside the gap walks out")

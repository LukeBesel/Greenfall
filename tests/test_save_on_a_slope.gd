extends GutTest
## Continue on a spot where Lumi stood on something sloped (a snow bank, a wreck's side): the floor
## search met the slope under his middle, found his foot's edge inside it and left him on the ground
## below, inside the thing (planet/sphere/sphere_motor.gd _stand_on_floor).

const R: float = 1840.0

var lumi: Patch


func _place(tilt_deg: float) -> float:
	var surf := SphereSurface.new(R)
	lumi = Patch.new()
	lumi.input = FeelProbe.FeelInput.new()
	lumi.enable_sphere(surf, null)
	add_child_autofree(lumi)
	lumi.sphere_motor.flat_slide = true
	lumi.sphere_motor.use_ray = true
	lumi.sphere_motor.ray_mask |= PhysLayers.WORLD
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.WORLD
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(6.0, 1.0, 6.0)
	b.add_child(cs)
	add_child_autofree(b)
	b.global_transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(tilt_deg)), Vector3(0, R + 1.2, 0))
	for i: int in 3:
		await get_tree().physics_frame
	var top: float = 1.2 + 0.5 / cos(deg_to_rad(tilt_deg))
	lumi.place_on_sphere(Vector3(0, R + top + 0.08, 0), Vector3.FORWARD, true)
	for i: int in 4:
		await get_tree().physics_frame
	gut.p("top %.2f, Lumi %.2f" % [top, lumi.sphere.altitude(lumi.global_position)])
	return lumi.sphere.altitude(lumi.global_position) - top


func test_he_wakes_on_the_slope_he_stood_on() -> void:
	assert_gt(await _place(35.0), -0.1)


func test_he_wakes_on_a_level_deck_as_before() -> void:
	var over: float = await _place(0.0)
	assert_between(over, -0.05, 0.1)

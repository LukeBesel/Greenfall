extends GutTest
## A tree's crown may not hide Lumi from the camera that follows him.


func after_each() -> void:
	FloraKit.set_sight(0.0)


func test_a_crown_opens_between_the_camera_and_lumi_only_while_it_follows_him() -> void:
	FloraKit.set_sight(8.04)
	assert_almost_eq(FloraKit.sight, 8.0, 0.05)
	FloraKit.set_sight(0.0)
	assert_eq(FloraKit.sight, 0.0)
	# The shader only opens a material that has near_fade.
	for m: ShaderMaterial in [TownGreen.materials()[1], FloraKit.material_near_fade()]:
		assert_gt(float(m.get_shader_parameter("near_fade")), 0.0, "crowns open")
	for m: ShaderMaterial in [TownGreen.materials()[0], FloraKit.material()]:
		assert_true(is_zero_approx(float(m.get_shader_parameter("near_fade") if m.get_shader_parameter("near_fade") != null else 0.0)), "grass and moss stay whole")

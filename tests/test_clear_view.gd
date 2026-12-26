extends GutTest
## A tree's crown may not hide Lumi from the camera that follows him.

const GreenKit := preload("res://planet/sites/character/green_kit.gd")
const StreetLantern := preload("res://planet/street_lantern.gd")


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


func test_what_stands_along_a_street_opens_too() -> void:
	var kit := KitMesh.Builder.new(1, {}, "broken")
	kit.cyl("paint:#2c2e31", 0.1, 4.0, Transform3D.IDENTITY)
	kit.cyl("trim:red", 0.1, 0.1, Transform3D.IDENTITY)
	var mi: MeshInstance3D = autofree(KitMesh.instance(kit, "broken", false))
	var plain := mi.get_active_material(0) as ShaderMaterial
	assert_eq(plain.shader, KitMat.SHADER, "a machine stays whole")
	KitMat.open_up(mi)
	for i: int in mi.mesh.get_surface_count():
		assert_true((mi.get_active_material(i) as ShaderMaterial).shader in KitMat.OPEN_SHADERS.values(), mi.mesh.surface_get_name(i))
	assert_eq((mi.get_active_material(0) as ShaderMaterial).get_shader_parameter("rust"), plain.get_shader_parameter("rust"), "with the same wear")
	assert_same(KitMat.opens(plain), KitMat.opens(plain), "one material for them all")
	assert_eq(StreetLantern.enamel().shader, KitMat.OPEN_SHADERS[KitMat.SHADER], "lamp posts")


func test_a_signal_post_still_opens_after_the_yard_changes_state() -> void:
	var town := StreetFurniture.new()
	add_child_autofree(town)
	town._body = PropColliders.body(town, "FurnitureBody")
	town._traffic_light(Vector2(22, 22), Vector2(30, 30))
	await town._flush()
	for st: String in ["broken", "repaired"]:
		town.set_state(st)
		for mi: MeshInstance3D in town._meshes:
			for i: int in mi.mesh.get_surface_count():
				assert_true((mi.get_active_material(i) as ShaderMaterial).shader in KitMat.OPEN_SHADERS.values(), "%s %s" % [st, mi.mesh.surface_get_name(i)])
	assert_gt(town._meshes.size(), 0)


func test_a_bare_tree_and_a_fence_are_wood() -> void:
	for key: String in [GreenKit.BARK, GreenKit.PICKET, GreenKit.TIMBER, GreenKit.TIMBER_DARK]:
		assert_true(key.begins_with("wood:"), key)

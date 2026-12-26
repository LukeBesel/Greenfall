extends GutTest
## [anvil-look] Anvil's ground: a base's ground is worked out in the base's own frame wherever it
## stands on the globe, wears soot, ash and a rim from data, and the kit reads its files once.


func _kit_at(xf: Transform3D) -> AnvilEnv:
	var host := Node3D.new()
	add_child_autofree(host)
	host.global_transform = xf
	var kit: AnvilEnv = AnvilEnv.kit()
	host.add_child(kit)
	return kit


func test_site_ground_follows_a_tilted_base() -> void:
	# A base on the globe's equator: its up is world +X.
	var basis := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))
	var kit: AnvilEnv = _kit_at(Transform3D(basis, Vector3(3681, 0, 0)))
	var inv: Transform3D = kit.terrain_mat.get_shader_parameter("site_inv")
	assert_almost_eq((inv * Vector3(3681, 0, 0)).length(), 0.0, 0.01, "the pad's centre is the site frame's origin")
	assert_almost_eq((inv.basis * Vector3(1, 0, 0)).y, 1.0, 0.001, "the pad's up is +Y in the site frame")
	var slag_inv: Transform3D = kit.slag_mat.get_shader_parameter("site_inv")
	assert_true(slag_inv.is_equal_approx(inv), "slag heaps share the frame")
	# A material handed out later (ridges, tips) joins in, and a moved base is followed.
	var ridge: ShaderMaterial = kit._terrain_material(0.55)
	assert_true((ridge.get_shader_parameter("site_inv") as Transform3D).is_equal_approx(inv))
	(kit.get_parent() as Node3D).global_position = Vector3(0, 3681, 0)
	kit.force_update_transform()
	var moved: Transform3D = kit.terrain_mat.get_shader_parameter("site_inv")
	assert_almost_eq((moved * Vector3(0, 3681, 0)).length(), 0.0, 0.01)


func test_two_bases_do_not_wear_the_same_soot() -> void:
	var a: AnvilEnv = _kit_at(Transform3D(Basis(), Vector3(0, 3681, 0)))
	var b: AnvilEnv = _kit_at(Transform3D(Basis(), Vector3(2100, 3023, 0)))
	assert_ne(a.terrain_mat.get_shader_parameter("site_shift"), b.terrain_mat.get_shader_parameter("site_shift"))


func test_site_ground_comes_from_data() -> void:
	var sg: Dictionary = AnvilEnv.load_json(AnvilEnv.DATA_PATH).get("site_ground", {})
	assert_false(sg.is_empty(), "anvil.json site_ground")
	var kit: AnvilEnv = _kit_at(Transform3D())
	assert_almost_eq(float(kit.terrain_mat.get_shader_parameter("site_zone")), float(sg.get("amount", 1.0)), 0.001)
	assert_almost_eq(float(kit.terrain_mat.get_shader_parameter("works_r")), float(sg["works_r"]), 0.001)
	assert_gt(float(sg["works_r"]), 13.0, "soot reaches past the clear core")
	var soot: Vector3 = kit.terrain_mat.get_shader_parameter("soot_col")
	var ash: Vector3 = kit.terrain_mat.get_shader_parameter("ash_col")
	assert_lt(soot.length(), 0.2, "soot is dark")
	assert_gt(ash.x + ash.y + ash.z, 1.3, "ash is pale")
	assert_lt(absf(ash.x - ash.z), 0.15, "ash is grey, not orange")


func test_flat_field_keeps_world_space() -> void:
	# The flat-era env (not a kit) leaves the shader's defaults: identity frame, no zones.
	var env := AnvilEnv.new()
	autofree(env)
	env.entry = AnvilEnv.planet_entry()
	var m: ShaderMaterial = env._terrain_material(0.0)
	assert_null(m.get_shader_parameter("site_inv"))
	assert_null(m.get_shader_parameter("site_zone"))


func test_kit_reads_its_files_once() -> void:
	var a: Dictionary = AnvilEnv.planet_entry()
	var b: Dictionary = AnvilEnv.planet_entry()
	assert_eq(a.get("name"), "Anvil")
	a["name"] = "changed by a caller"
	assert_eq(b.get("name"), "Anvil", "callers get their own copy")
	assert_eq(AnvilEnv.planet_entry().get("name"), "Anvil")


func test_shader_has_the_look_uniforms() -> void:
	var sh: Shader = load("res://planet/planets/anvil/anvil_terrain.gdshader")
	var names: Array = []
	for u: Dictionary in sh.get_shader_uniform_list():
		names.append(str(u["name"]))
	for want: String in ["site_inv", "site_zone", "works_r", "site_shift", "soot_col", "ash_col", "rim_r", "rim_col"]:
		assert_has(names, want)


## A picture the kit forgets to hand over comes out white, without a word.
func test_the_ground_gets_every_picture_it_asks_for() -> void:
	var kit: AnvilEnv = _kit_at(Transform3D())
	for u: Dictionary in kit.terrain_mat.shader.get_shader_uniform_list():
		if int(u["type"]) == TYPE_OBJECT:
			assert_not_null(kit.terrain_mat.get_shader_parameter(str(u["name"])), str(u["name"]))
			assert_not_null(kit.slag_mat.get_shader_parameter(str(u["name"])), str(u["name"]) + " on the slag")

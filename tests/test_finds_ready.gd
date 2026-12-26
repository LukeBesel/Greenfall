extends GutTest
## A find, a cosmetic or the rocket seen for the first time must not stop the game while its shader is made (a hat's cloth
## did, for 5.6 s, 23 Dec 2026): all of them are in data/shader_preheat.json, and in the part made in play.

const Audit := preload("res://tools/scene_freezes/find_audit.gd")


func test_every_find_and_cosmetic_is_prepared() -> void:
	var missing: Dictionary = Audit.missing(self)
	assert_eq(missing.keys(), [], "run tools/scene_freezes/find_audit.tscn -- --write\n%s" % "\n".join(Audit.lines(missing)))


func test_what_the_finds_need_waits_until_the_game_has_loaded() -> void:
	var early: Array = ShaderPreheat._listed("")
	assert_false("res://systems/glim/glim_fabric.gdshader" in early, "the loading screen doesn't wait for a hat")
	assert_true("res://systems/glim/glim_fabric.gdshader" in ShaderPreheat._listed("later_"))
	var late: Dictionary = ShaderPreheat._layouts("later_layouts")
	for key: String in late:
		if key.begins_with("res://"):
			assert_true(ResourceLoader.exists(key), key)
		else:
			assert_true(JSON.parse_string(key) is Dictionary, key)
		for hex: String in late[key]:
			var mesh := ShaderPreheat.box_of(hex.hex_to_int())
			assert_eq(mesh.surface_get_format(0) & (0xffffff | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES), hex.hex_to_int(), "%s %s" % [key, hex])


func test_the_first_picture_is_prepared_before_what_it_does_not_show() -> void:
	var all: Array = ShaderPreheat._listed("")
	var last: Array = ShaderPreheat._last_of(all)
	var listed: Array = JSON.parse_string(FileAccess.get_file_as_string(ShaderPreheat.LIST))["last"]
	assert_eq(last.size(), listed.filter(func(k: String) -> bool: return all.map(ShaderPreheat._key).has(k)).size())
	assert_gt(last.size(), 20)
	for shown: String in ["res://art/shaders/hero_paint.gdshader", "res://planet/sphere/sphere_ground.gdshader", "res://art/kit/kit_surface.gdshader"]:
		assert_true(shown in all and shown not in last, shown)


func test_a_stage_in_pieces_builds_only_what_the_scene_shows() -> void:
	var st := SpaceStage.new()
	st.only = "garden"
	st.in_pieces = true
	add_child_autofree(st)
	assert_false(st.has_set("garden"), "nothing is built in the frame that asks for it")
	st.raise()
	for i: int in 600:
		if st.has_set("garden"):
			break
		await get_tree().process_frame
	assert_true(st.has_set("garden"))
	assert_null(st.ark, "no ark")
	assert_lt((st.root_of("garden").get_node("Dome") as Node3D).position.y, -0.4, "the glass's underside is under the lawn, not in it")
	assert_null(st.vault_pod, "no vault")
	assert_not_null(st.lumi)
	assert_eq(st.vp.msaa_3d, Viewport.MSAA_DISABLED, "the antialiasing Godot makes pipelines ahead for")
	st.show_set("garden")
	assert_true(st.lumi.is_visible_in_tree())


func test_a_plant_thinned_on_a_worker_is_the_same_plant() -> void:
	var full: Mesh = AssetLib.model_mesh("shrub_02")
	AssetLib._lite.erase("shrub_02@2500")
	AssetLib._lite_by_rid.erase(AssetLib._lite_key(full, 2500))
	var here: Mesh = AssetLib.model_mesh_lite("shrub_02", 2500)
	AssetLib._lite.erase("shrub_02@2500")
	AssetLib._lite_by_rid.erase(AssetLib._lite_key(full, 2500))
	await AssetLib.lite_ahead("shrub_02", 2500)
	assert_true(AssetLib._lite_by_rid.has(AssetLib._lite_key(full, 2500)), "ready before it is asked for")
	var ahead: Mesh = AssetLib.model_mesh_lite("shrub_02", 2500)
	assert_ne(ahead, here)
	assert_eq(ahead.surface_get_arrays(0)[Mesh.ARRAY_INDEX], here.surface_get_arrays(0)[Mesh.ARRAY_INDEX])
	assert_eq(ahead.surface_get_arrays(0)[Mesh.ARRAY_VERTEX], here.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	assert_eq(ahead.surface_get_material(0), here.surface_get_material(0))

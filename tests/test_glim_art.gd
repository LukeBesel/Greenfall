extends GutTest
## Exercise the real flight model in both an isolated scene and the Locker.

const Hats := preload("res://systems/glim/glim_hats.gd")

var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _motion: bool
var _dev: bool


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_world = GameState.world
	_motion = Settings.reduced_motion
	_dev = Glim.dev_all
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	Settings.reduced_motion = false
	Glim.dev_all = false
	Glim.set_found()
	YardBuilds.mark_built("locker")


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world
	Settings.reduced_motion = _motion
	Glim.dev_all = _dev


func _own(id: String) -> void:
	Glim.st()["owned"].append(Glim.key_of("hats", id))


func test_carbon_and_segmented_pearl_use_a_level_hover_ring() -> void:
	assert_true(Glim.wear("shells","carbon"))
	var bot := GlimBot.new()
	add_child_autofree(bot)
	assert_true(bot._halo.visible)
	assert_true(bot._display.get_shader_parameter("carbon"))
	assert_false(bot._wrap[0].visible)
	assert_true(Glim.wear("shells", "pearl"))
	assert_true(Glim.wear("tops", "antenna"))
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	bot.apply_look()
	assert_true(bot._halo.visible)
	assert_eq(bot._halo.get_parent(),bot)
	assert_false(bot._display.get_shader_parameter("carbon"))
	assert_true(bot._wrap[0].visible)
	assert_true(bot._top.visible)
	assert_eq(bot._top_id, "antenna")
	assert_true(Glim.wear("shells", "carbon"))
	bot.apply_look()
	assert_true(bot._halo.visible)


func test_every_find_and_worn_colour_has_one_solid_centred_mesh() -> void:
	var bot := GlimBot.new()
	add_child_autofree(bot)
	var families := Glim.hat_families()
	assert_eq(families.size(), 9)
	for group: Array in families.values():
		_own(group.front())
	var before := JSON.stringify(Glim.st())
	var colors := {}
	for item: Dictionary in Glim.hats():
		var id := str(item["id"])
		var prop := Hats.prop(id)
		assert_eq(prop.get_child_count(), 1, id)
		var piece := prop.get_child(0) as MeshInstance3D
		var box := prop.transform * piece.transform * piece.mesh.get_aabb()
		assert_almost_eq(box.get_longest_axis_size(), 0.38, 0.001, id)
		assert_lt(box.get_center().length(), 0.001, id)
		bot.preview_hat(id)
		assert_eq(bot._hat_socket.get_child_count(), 1, id)
		assert_false(bot._top.visible)
		assert_eq(bot._hat_id, id)
		assert_eq(bot._hat_mesh.mesh, piece.mesh, "find and preview share " + id)
		assert_eq(piece.mesh.get_surface_count(), 1, id)
		if item.get("shape") == "cap":
			var tip := piece.basis * Vector3.FORWARD
			assert_eq(tip.z > 0, bool(item.get("backward", false)), id)
			if colors.has(item["color"]):
				assert_eq(colors[item["color"]], piece.mesh)
			else:
				assert_false(piece.mesh in colors.values())
				colors[item["color"]] = piece.mesh
		prop.free()
	assert_eq(colors.size(), 4)
	bot.preview_hat("")
	assert_eq(bot._hat_socket.get_child_count(), 0)
	assert_true(bot._top.visible)
	assert_eq(JSON.stringify(Glim.st()), before)


func test_live_monogram_is_local_until_set_and_clear_restores_original_patches() -> void:
	_own("cap_mint")
	assert_true(Glim.equip_hat("cap_back_red"))
	var bot := GlimBot.new()
	add_child_autofree(bot)
	var unmarked := bot._hat_mesh.mesh
	bot.preview_initial("p")
	assert_eq(bot._hat_initial, "P")
	assert_ne(bot._hat_mesh.mesh, unmarked)
	assert_eq(bot._hat_mesh.mesh.get_surface_count(), 1)
	assert_eq(Glim.hat_initial(), "")
	bot.apply_look()
	assert_eq(bot._hat_mesh.mesh, unmarked)
	assert_true(Glim.set_hat_initial("L"))
	bot.apply_look()
	assert_eq(bot._hat_initial, "L")
	assert_ne(bot._hat_mesh.mesh, unmarked)
	assert_true(Glim.set_hat_initial(""))
	bot.apply_look()
	assert_eq(bot._hat_mesh.mesh, unmarked)
	for group: Array in Glim.hat_families().values():
		_own(group.front())
		bot.preview_hat(group.front())
		var original := bot._hat_mesh.mesh
		bot.preview_initial("F")
		assert_eq(bot._hat_socket.get_child_count(), 1)
		assert_ne(bot._hat_mesh.mesh, original)
		bot.preview_initial("")
		assert_eq(bot._hat_mesh.mesh, original)


func test_locker_groups_locked_variants_and_changes_direction_without_losing_colour() -> void:
	_own("cap_mint")
	assert_true(Glim.wear("tops", "antenna"))
	var editor := GlimPanel.GlimLooksEditor.new()
	add_child_autofree(editor)
	assert_eq(editor._hat_cells.size(), 9)
	assert_eq(editor._hat_cells["bucket"].text, "???")
	assert_true(editor._hat_cells["bucket"].disabled)
	editor._preview.preview_hat("bucket_red")
	assert_eq(editor._preview._hat_id, "")
	editor._next.pressed.emit()
	assert_false(editor._preview.visible)
	editor._hat_cells["cap"].pressed.emit()
	assert_true(editor._preview.visible)
	editor._tones["cap_red"].pressed.emit()
	editor._direction_buttons[1].pressed.emit()
	assert_true(editor._tones["cap_back_red"].visible)
	assert_false(editor._tones["cap_red"].visible)
	assert_eq(editor._preview._hat_id, "cap_back_red")
	assert_eq(Glim.equipped_hat(), "")
	editor._initial.text = "c"
	editor._initial.text_changed.emit("c")
	assert_eq(editor._preview._hat_initial, "C")
	assert_eq(Glim.hat_initial(), "")
	editor._apply_letter.pressed.emit()
	assert_eq(Glim.hat_initial(), "C")
	editor._hat_wear.pressed.emit()
	assert_eq(Glim.equipped_hat(), "cap_back_red")
	assert_false(editor._preview._top.visible)
	editor._direction_buttons[0].pressed.emit()
	assert_eq(editor._preview._hat_id, "cap_red")
	assert_eq(Glim.equipped_hat(), "cap_back_red")
	editor._initial.text = "h"
	editor._initial.text_changed.emit("h")
	editor._hat_wear.pressed.emit()
	assert_eq(Glim.hat_initial(), "H")
	editor._initial.text = "k"
	editor._initial.text_changed.emit("k")
	editor._hat_remove.pressed.emit()
	assert_eq(Glim.equipped_hat(), "")
	assert_eq(Glim.hat_initial(), "H")
	assert_eq(Glim.worn("tops"), "antenna")
	assert_true(editor._preview._top.visible)
	assert_false(editor._monogram.visible)
	await get_tree().process_frame


func test_reduced_motion_stops_accessory_bounce_and_keeps_projection_at_lens() -> void:
	_own("manta_plush")
	var bot := GlimBot.new()
	add_child_autofree(bot)
	bot.preview_hat("manta_plush")
	bot.celebrate()
	bot._process(0.25)
	assert_ne(bot._hat_socket.rotation, Vector3.ZERO)
	Settings.reduced_motion = true
	bot.aim_lens(Vector3(2, -3, -4))
	bot._process(0.1)
	assert_eq(bot._hat_socket.rotation, Vector3.ZERO)
	var start := bot.projection_origin()
	assert_almost_eq(start.length(), GlimBot.PROJECTOR.length() * GlimBot.SIZE, 0.001)
	bot._process(0.3)
	assert_lt(start.distance_to(bot.projection_origin()), 0.001)


func test_six_lumi_matches_use_their_own_plating_and_factory_lamps() -> void:
	var finishes := {
		"aurora":"pearl", "bolt":"marigold", "sprout":"clover",
		"pixel":"cherry", "nova":"amethyst", "patch":"rescue"
	}
	var bot := GlimBot.new()
	add_child_autofree(bot)
	bot.set_process(false)
	var forms: Array = []
	var lamps: Array = []
	GameState.stats["hexes_cleaned"] = 12
	var starting := Glim.worn("shells")
	for design: String in finishes:
		var id: String = finishes[design]
		assert_eq(Glim.paired_shell(design),id)
		assert_true(Designs.ids().has(design))
		bot.preview_finish("shells",id)
		assert_eq(Glim.worn("shells"),starting)
		assert_eq(bot._profile,id)
		assert_false(forms.has(bot._wrap[0].mesh))
		forms.append(bot._wrap[0].mesh)
		for surface in bot._wrap:
			assert_eq(surface.mesh.get_surface_count(),1)
		var lamp := Glim.light_for(id,"matched")
		assert_false(lamp in lamps)
		lamps.append(lamp)
		assert_eq(bot._lift_mat.get_shader_parameter("tint"),lamp)
		assert_eq(bot._display.get_shader_parameter("glow"),lamp)
		assert_eq(bot._panel_mat.get_shader_parameter("lamp"),lamp)
		assert_eq(bot._shell_mat.get_shader_parameter("lamp"),lamp)
		assert_eq(bot._halo.get_parent(),bot)
	assert_eq(Glim.paired_shell("missing"),"")
	assert_true(Glim.look_unlocked("shells","seafoam"))
	assert_eq(Glim.light_for("cherry","rose"), Glim.light_for("clover","rose"))


func test_the_three_new_finishes_reward_the_first_clearings_or_a_matching_lumi_unlock() -> void:
	for pair in [["clover",2,"sprout"], ["cherry",5,"pixel"], ["rescue",12,"patch"]]:
		var id := str(pair[0])
		GameState.stats["hexes_cleaned"] = int(pair[1])-1
		assert_false(Glim.wear("shells",id))
		GameState.flags["skins_unlocked"] = [pair[2]]
		assert_true(Glim.look_unlocked("shells",id))
		GameState.flags["skins_unlocked"] = []
		GameState.stats["hexes_cleaned"] = int(pair[1])
		assert_true(Glim.wear("shells",id))
		Glim.remember_designs()
		GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
		GameState.stats["hexes_cleaned"] = 0
		assert_true(Glim.look_unlocked("shells",id))
		assert_eq(Glim.worn("shells"),id)


func test_hat_arrows_wrap_without_equipping_or_revealing_locked_items() -> void:
	_own("cap_red")
	var editor := GlimPanel.GlimLooksEditor.new()
	add_child_autofree(editor)
	var choices := 0
	for item: Dictionary in Glim.hats():
		if Glim.hat_owned(item.id):
			choices += 1
	var forward := editor._hat_carousel.get_child(2) as Button
	for i in choices:
		forward.pressed.emit()
		assert_ne(editor._hat_choice,"")
		assert_true(Glim.hat_owned(editor._hat_choice))
		assert_eq(Glim.equipped_hat(),"")
	forward.pressed.emit()
	assert_eq(editor._hat_choice,"")
	editor._hat_carousel.get_child(0).pressed.emit()
	assert_ne(editor._hat_choice,"")


func test_unearned_colors_have_locks_and_the_design_is_blacked_out() -> void:
	var editor := GlimPanel.GlimLooksEditor.new()
	add_child_autofree(editor)
	var locks := 0
	for item: Dictionary in Glim.looks("shells"):
		var button := editor._swatches.find_child("shells_"+str(item.id),true,false)
		var locked := not Glim.look_unlocked("shells",item.id)
		assert_eq(button.get_meta("locked",false),locked)
		if locked:
			locks += 1
	assert_gt(locks,0)
	editor._next.pressed.emit()
	assert_true(editor._unknown.visible)
	assert_false(editor._studio.visible)

extends GutTest
## Cosmetic progress, the Locker's real preview and the shoulder companion.

var _flags: Dictionary
var _stats: Dictionary
var _funds: Dictionary
var _world: Dictionary
var _dev: bool
var _motion: bool
var _radius: float
var _upgrades: Dictionary


class TugWorld extends Node:
	var patch := Node3D.new()
	var view: Node
	var pulled: Array[int] = []

	func move_piece(pid: int, _pos: Vector3) -> void:
		pulled.append(pid)


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_funds = GameState.currencies
	_world = GameState.world
	_dev = Glim.dev_all
	_motion = Settings.reduced_motion
	_radius = JunkCube.planet_radius
	_upgrades = GameState.upgrades
	GameState.upgrades = {}
	JunkCube.planet_radius = 0.0
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.currencies = {"cubes": BigNum.from_float(50.0), "parts": BigNum.zero()}
	Glim.dev_all = false
	Settings.reduced_motion = false


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _funds
	GameState.world = _world
	Glim.dev_all = _dev
	Settings.reduced_motion = _motion
	JunkCube.planet_radius = _radius
	GameState.upgrades = _upgrades


func test_no_rewards_or_previews_before_the_locker_even_past_the_targets() -> void:
	Glim.set_found()
	GameState.stats = {"hexes_cleaned": 25000.0, "glim_scans": 200.0}
	GameState.currencies["cubes"] = BigNum.from_float(500.0)
	Glim.remember_designs()
	assert_true((Glim.st()["owned"] as Array).is_empty())
	assert_false(Glim.design_unlocked("moon_moth"))
	assert_false(Glim.equip_design("bumble"))
	assert_false(Glim.buy_look("shells", "sunset"))
	assert_false(Glim.look_unlocked("tops", "sprout"))
	assert_eq(GameState.get_currency("cubes").to_float(), 500.0)
	var bot := GlimBot.new()
	add_child_autofree(bot)
	bot.preview_design("moon_moth")
	assert_eq(bot._wings.design, "lantern")
	YardBuilds.mark_built("locker")
	Glim.remember_designs()
	assert_true(Glim.design_unlocked("moon_moth"))
	assert_true(Glim.equip_design("bumble"))


func test_old_save_keeps_its_paint_and_qualifies_for_earned_wings() -> void:
	YardBuilds.mark_built("locker")
	GameState.flags["glim_repaired"] = true
	GameState.flags["glim"] = {"shells": "sunset", "glows": "ember", "tops": "halo",
		"owned": ["shells:sunset"], "tiers": {"light": 3, "scan": 3, "magnet": 2, "auto": 2}}
	assert_true(Glim.is_found())
	GameState.stats["hexes_cleaned"] = 12000
	Glim.remember_designs()
	assert_eq(Glim.equipped_design(), "lantern")
	assert_true(Glim.equip_design("moon_moth"))
	assert_eq(Glim.worn("shells"), "sunset")
	assert_eq(Glim.worn("glows"), "ember")
	assert_eq(Glim.worn("tops"), "halo")
	assert_eq(Glim.total_tiers(), 10)
	assert_eq(GameState.get_currency("cubes").to_float(), 50.0)
	assert_eq(GameState.get_currency("parts").to_float(), 0.0)
	assert_false(Glim.equip_design("missing"))
	assert_eq(Glim.equipped_design(), "moon_moth")
	Glim.st()["designs"] = "retired"
	assert_eq(Glim.equipped_design(), "lantern")


func test_designs_need_real_progress_and_never_charge_for_looks() -> void:
	YardBuilds.mark_built("locker")
	Glim.set_found()
	var ids: Array[String] = []
	for d: Dictionary in Glim.designs():
		var id := str(d["id"])
		assert_false(id in ids)
		ids.append(id)
		assert_false((d["unlock"] as Dictionary).has("cost"))
		if id == "lantern":
			continue
		assert_false(Glim.design_unlocked(id))
		assert_ne(Glim.design_hint(id), "")
		assert_false(Glim.equip_design(id))
	assert_eq(Glim.equipped_design(), "lantern")
	GameState.stats["glim_scans"] = 99
	assert_false(Glim.design_unlocked("bumble"))
	GameState.inc_stat("glim_scans")
	assert_true(Glim.equip_design("bumble"))
	assert_eq(Glim.design_hint("bumble"), "")
	GameState.stats["hexes_cleaned"] = 400
	assert_true(Glim.design_unlocked("leafwing"))
	assert_false(Glim.design_unlocked("sunbird"))
	Glim.st()["tiers"] = {"light": 3, "scan": 3, "magnet": 2, "auto": 3, "music": 1}
	assert_true(Glim.design_unlocked("manta"))
	assert_false(Glim.design_unlocked("moon_moth"))
	assert_eq(GameState.get_currency("cubes").to_float(), 50.0)


func test_earned_wings_and_colours_survive_json_without_the_previous_world_stats() -> void:
	YardBuilds.mark_built("locker")
	Glim.set_found()
	GameState.stats = {"hexes_cleaned": 2500.0, "glim_scans": 100.0}
	Glim.remember_designs()
	Glim.remember_designs()
	assert_true(Glim.equip_design("sunbird"))
	assert_true(Glim.wear("tops", "sprout"))
	var owned: Array = Glim.st()["owned"]
	assert_eq(owned.count("designs:sunbird"), 1)
	assert_false("tops:beanie" in owned)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.stats = {}
	assert_true(Glim.design_unlocked("bumble"))
	assert_true(Glim.design_unlocked("leafwing"))
	assert_eq(Glim.equipped_design(), "sunbird")
	assert_true(Glim.look_unlocked("tops", "sprout"))
	assert_eq(Glim.worn("tops"), "sprout")


func test_preview_earned_designs_uses_shared_paint_without_equipping() -> void:
	YardBuilds.mark_built("locker")
	GameState.stats = {"hexes_cleaned": 12000.0, "glim_scans": 100.0}
	Glim.st()["tiers"] = {"light": 3, "scan": 3, "magnet": 2, "auto": 3, "music": 1}
	Glim.set_found()
	var bot := GlimBot.new()
	add_child_autofree(bot)
	var before := JSON.stringify(GameState.flags)
	for d: Dictionary in Glim.designs():
		var id := str(d["id"])
		bot.preview_design(id)
		assert_eq(bot._wings.design, id)
		assert_eq(bot._wings.get_child_count(), 0 if id == "lantern" else 2)
		if id != "lantern":
			for hinge: Node in bot._wings.get_children():
				assert_gte(hinge.get_child_count(), 3, "each side has a shell, trim and light")
				for part: MeshInstance3D in hinge.get_children():
					assert_gt(part.mesh.get_surface_count(), 0)
		assert_eq(bot._shell_mat.get_shader_parameter("paint"), Glim.worn_color("shells"))
		assert_eq(bot._core_mat.emission, Glim.worn_color("glows"))
	bot.apply_look()
	assert_eq(bot._wings.design, "lantern")
	assert_eq(JSON.stringify(GameState.flags), before)
	await get_tree().process_frame


func test_locker_cycles_both_directions_and_equips_only_earned_designs() -> void:
	YardBuilds.mark_built("locker")
	Glim.set_found()
	var ed := GlimPanel.GlimLooksEditor.new()
	add_child_autofree(ed)
	assert_eq(ed._preview._wings.design, "lantern")
	ed._next.pressed.emit()
	assert_eq(ed._title.text, tr(Glim.designs()[1].name))
	assert_false(ed._preview.visible)
	assert_true(ed._unknown.visible)
	assert_eq(ed._preview._wings.design, "lantern", "no locked mesh built")
	assert_true(ed._equip.disabled)
	assert_ne(ed._detail.text, "")
	assert_eq(Glim.equipped_design(), "lantern")
	GameState.stats["glim_scans"] = 100
	ed.rebuild()
	assert_true(ed._preview.visible)
	assert_eq(ed._preview._wings.design, "bumble")
	assert_false(ed._equip.disabled)
	ed._equip.pressed.emit()
	assert_eq(Glim.equipped_design(), "bumble")
	assert_true(ed._equip.disabled)
	var previous: Button = ed._next.get_parent().get_child(0)
	previous.pressed.emit()
	previous.pressed.emit()
	assert_eq(ed._index, Glim.designs().size() - 1)
	assert_eq(Glim.equipped_design(), "bumble")
	await get_tree().process_frame


func test_reduced_motion_keeps_the_light_and_holds_the_flight_pose() -> void:
	YardBuilds.mark_built("locker")
	GameState.stats["hexes_cleaned"] = 400
	Glim.set_found()
	var bot := GlimBot.new()
	bot.preview_design("leafwing")
	add_child_autofree(bot)
	var wing: Node3D = bot._wings.get_child(0)
	bot.celebrate()
	bot._process(0.25)
	assert_gt(bot._root.position.y, 0.1)
	assert_ne(wing.rotation, Vector3.ZERO)
	Settings.reduced_motion = true
	bot.scanning = 1.0
	bot._process(0.1)
	assert_eq(wing.rotation, Vector3.ZERO)
	assert_eq(bot._root.position, Vector3.ZERO)
	assert_eq(bot._root.rotation, Vector3.ZERO)
	assert_true(bot.light.visible)
	assert_gt(bot.light.light_energy, 0.0)
	bot.celebrate()
	assert_eq(bot._joy, 0.0)


func test_companion_keeps_up_and_recovers_after_a_frame_hitch() -> void:
	Glim.set_found()
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	var bot := GlimBot.new()
	add_child_autofree(bot)
	bot.target = lumi
	bot.snap_to_target()
	for i: int in 60:
		lumi.position.x += 4.6 / 60.0
		bot._process(1.0 / 60.0)
	assert_lt(bot.position.distance_to(bot._follow_point()), 1.0)
	assert_lt(bot._bank, 0.0)
	bot._process(0.8)
	assert_lt(bot.position.distance_to(bot._follow_point()), 0.05)


func test_closeup_moves_the_follower_off_screen_until_both_pilots_return() -> void:
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	var bot := GlimBot.new()
	add_child_autofree(bot)
	bot.target = lumi
	bot.set_in_receiver(true)
	lumi.position.x = 19.0
	bot._process(0.1)
	assert_false(bot.visible)
	assert_eq(bot.position, bot._follow_point(), "the hidden companion still follows Lumi")
	lumi.hide()
	bot.set_in_receiver(false)
	assert_false(bot.visible, "a hidden pilot prevents a premature reappearance")
	lumi.show()
	bot._process(0.1)
	assert_true(bot.visible)


func test_scan_reaches_a_northward_piece_on_the_equator_and_points_back_at_it() -> void:
	JunkCube.planet_radius = 100.0
	var origin := Vector3.RIGHT * JunkCube.planet_radius
	var piece := origin.rotated(Vector3.BACK, 0.09)  # 9 m straight north
	var field := HexField.new()
	field.hex_axial.append(Vector2i(1, 0))
	field.hex_clean.append(0)
	field.hex_pieces.append(PackedInt32Array([0]))
	field.piece_pos.append(piece)
	field.piece_alive.append(1)
	field.piece_size.append(Pace.SIZE_SMALL)
	field.piece_vol.append(0.2)
	var scan := GlimScan.new()
	add_child_autofree(scan)
	scan.field = field
	assert_eq(scan.pulse(origin, [0] as Array[int]), 1)
	assert_almost_eq(scan._delay[0], 9.0 / GlimScan.RING_SPEED, 0.001)
	for still: bool in [false, true]:
		var pose := GlimScan.marker_transform(piece, 0.7, 0, 0.2, 1.2, still)
		assert_gt(pose.basis.y.normalized().dot((piece - pose.origin).normalized()), 0.999)
		if still:
			assert_eq(pose, GlimScan.marker_transform(piece, 0.7, 0, 1.0, 2.0, true))


func test_tidy_tug_respects_lift_strength_and_volume_even_on_a_small_model() -> void:
	Glim.set_found()
	Glim.st()["tiers"] = {"magnet": 1}
	var field := HexField.new()
	field.axial_to_id[Vector2i.ZERO] = 0
	field.hex_pieces.append(PackedInt32Array([0, 1, 2]))
	field.piece_pos = PackedVector3Array([Vector3.RIGHT * 2, Vector3.RIGHT * 2.5, Vector3.RIGHT * 3])
	field.piece_alive = PackedByteArray([1, 1, 1])
	field.piece_size = PackedByteArray([Pace.SIZE_SMALL, Pace.SIZE_LARGE, Pace.SIZE_SMALL])
	field.piece_vol = PackedFloat32Array([0.2, 0.2, 1.0])
	var yard := TugWorld.new()
	yard.view = yard
	add_child_autofree(yard)
	yard.add_child(yard.patch)
	var director := GlimDirector.new()
	director.set_process(false)
	director.world = yard
	director.scan = GlimScan.new()
	director.scan.field = field
	yard.add_child(director)
	yard.add_child(director.scan)
	director._magnet(0.1)
	assert_eq(yard.pulled, [0] as Array[int])

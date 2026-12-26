extends GutTest
## Exercise the module layout used by the cabinet. The standalone editor can be
## visible while its ancestor scroll is hidden, so check visibility in the tree.

var _flags: Dictionary
var _world: Dictionary
var _orbit: Dictionary
var _cur: Dictionary
var _stats: Dictionary
var _reduced: bool


# GameState.new_game leaves the campaign drive and survey intact.
var _previous_profile: Dictionary


func before_each() -> void:
	_previous_profile = CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	_flags = GameState.flags
	_world = GameState.world
	_orbit = GameState.orbit
	_cur = GameState.currencies.duplicate()
	_stats = GameState.stats
	_reduced = Settings.reduced_motion
	GameState.flags = {"skins_unlocked": ["aurora", "sprout"]}
	GameState.world = {}
	GameState.orbit = {}
	GameState.stats = {}
	Settings.reduced_motion = true
	YardBuilds.mark_built("locker")
	LockerPanel.add_editor("lumi", func(_w: Node) -> Control: return Label.new())


func after_each() -> void:
	CradleMode.profile = _previous_profile
	LockerPanel.remove_editor("lumi")
	GameState.flags = _flags
	GameState.world = _world
	GameState.orbit = _orbit
	GameState.currencies = _cur
	GameState.stats = _stats
	Settings.reduced_motion = _reduced


func _panel(fleet: Fleet = null) -> LockerPanel:
	var p := LockerPanel.new()
	p.modules = true
	p.fleet = fleet
	p.size = Vector2(822, 402)
	add_child_autofree(p)
	return p


## The first Locker may stand at a far base. Its page said to build one, and the tab keys called a function on nothing.
func test_a_locker_of_a_far_base_opens_and_the_tab_keys_do_no_harm() -> void:
	GameState.world = {}
	GameState.flags = {}
	for paid: bool in [false, true]:
		if paid:
			FarYard.mark_built(9, "locker")
		var cl := LockerPanel.open_overlay(null)
		var lp := cl.find_children("*", "LockerPanel", true, false)[0] as LockerPanel
		await wait_process_frames(3)
		assert_eq(not lp._who_btns.is_empty(), paid, "the tabs are there once a Locker is paid for")
		lp.next_tab(1)
		lp.next_tab(-1)
		cl.free()
		get_tree().paused = false


func test_five_positions_stay_put_and_locked_targets_never_open() -> void:
	var p := _panel()
	var ids: Array[String] = []
	for btn: Button in p._who_btns:
		ids.append(str(btn.get_meta("who")))
	assert_eq(ids, ["target:lumi", "target:glim", "bots", "rocket", "cats"])
	assert_true(p._who_btns[1].disabled)
	assert_true(p._who_btns[3].disabled)
	p.set_editing("rocket")
	p.set_editing("target:glim")
	assert_eq(p.editing(), "target:lumi")
	assert_true(p._editor is Label)
	YardBuilds.mark_built("shuttle")
	p._process(1.1)
	assert_false(p._who_btns[3].disabled, "the first built shuttle can be styled")
	p.set_editing("rocket")
	await wait_process_frames(3)
	assert_true(p._editor is LockerEditors.ShipEditor)
	assert_true(p._editor.is_visible_in_tree())
	assert_true(p._scroll.is_visible_in_tree())
	assert_gt(p._editor.size.y, 150.0)
	p.set_editing("target:lumi")
	assert_true(p._editor.is_visible_in_tree())
	await wait_process_frames(2)


func test_unlock_progress_uses_the_live_goal_and_never_previews_a_locked_bot() -> void:
	Research.grant("salvage_logic")
	GameState.stats["cubes_made"] = 172
	var p := _panel()
	p.set_editing("bots")
	await wait_process_frames(3)
	var editor := p._editor as LockerEditors.BotEditor
	assert_true(editor.is_visible_in_tree())
	assert_true(editor._ld._d_custom.is_visible_in_tree())
	assert_true(editor._ld.select_id("theme_bolt"))
	var detail := editor._ld
	assert_eq(detail._d_name.text, tr(LumiStyle.LOCKED_NAME))
	assert_not_null(detail._d_custom.material)
	assert_false(detail._d_btn.visible)
	assert_true(detail.get("_goal_card").is_visible_in_tree())
	assert_almost_eq(detail.get("_bar").value, 172.0 / 600.0, 0.001)
	GameState.stats["cubes_made"] = 300
	detail.refresh()
	assert_almost_eq(detail.get("_bar").value, 0.5, 0.001)
	assert_eq(detail.get("_amount").text, Designs.progress_text("bolt"))
	assert_eq(RobotDesign.theme_for("scoopie"), "")
	await wait_process_frames(2)


func test_new_job_can_be_dressed_before_its_first_hire() -> void:
	var fleet := Fleet.new()
	add_child_autofree(fleet)
	Research.grant("salvage_logic")
	var p := _panel(fleet)
	p.set_editing("bots")
	var editor := p._editor as LockerEditors.BotEditor
	assert_eq(editor._type, "scoopie")
	Research.unlock_story("haul_rig")
	p._process(1.1)
	editor.set_type("haulbug")
	assert_eq(editor._type, "haulbug")
	var detail := editor._ld
	assert_true(detail.select_id("theme_sprout"))
	var preview := detail._d_custom as ModelPreview
	assert_true(preview.is_visible_in_tree())
	assert_eq(preview.get("robot").type_id, "haulbug")
	assert_eq(preview.get("robot").theme_id, "sprout")
	assert_eq(preview.spin, 0.0)
	assert_eq(RobotDesign.theme_for("haulbug"), "", "browsing does not equip")
	detail._d_btn.pressed.emit()
	assert_eq(RobotDesign.theme_for("haulbug"), "sprout")
	var hire := fleet.spawn("haulbug", 1, Vector3.ZERO, 0.0, "Nix")
	assert_eq(hire.visual.theme_id, "sprout")
	editor.set_type("scoopie")
	assert_eq(detail._sel, "theme_")
	editor.set_type("haulbug")
	assert_eq(detail._sel, "theme_sprout")
	assert_eq(RobotDesign.theme_for("scoopie"), "")
	await wait_process_frames(2)


func test_rocket_trials_leave_the_worn_paint_alone_and_only_an_affordable_action_can_buy() -> void:
	YardBuilds.mark_built("shuttle")
	GameState.currencies["parts"] = BigNum.from_float(149)
	var p := _panel()
	p.set_editing("rocket")
	var detail := (p._editor as LockerEditors.ShipEditor)._ld
	assert_true(detail.select_id("paints_coral"))
	assert_eq((detail._d_custom as ModelPreview).spin, 0.0)
	assert_not_null(detail._d_custom.material)
	assert_true(detail._d_btn.disabled)
	assert_eq(ShipStyle.worn("paints"), "pearl")
	assert_false(ShipStyle.unlocked("paints", "coral"))
	GameState.currencies["parts"] = BigNum.from_float(155)
	detail.refresh()
	assert_false(detail._d_btn.disabled)
	assert_eq(ShipStyle.worn("paints"), "pearl")
	detail._d_btn.pressed.emit()
	assert_eq(ShipStyle.worn("paints"), "coral")
	assert_null(detail._d_custom.material)
	assert_almost_eq(GameState.currencies["parts"].to_float(), 5.0, 0.001)
	assert_false(detail._d_btn.visible)
	detail.set_category("glows")
	detail.set_category("paints")
	assert_eq(detail._sel, "paints_coral")
	await wait_process_frames(2)


func test_locker_arrows_wrap_and_skip_locked_categories() -> void:
	var panel := _panel()
	await wait_process_frames(3)
	var previous := panel._arrows[0]
	var next := panel._arrows[1]
	assert_false(previous.visible, "every tab fits: no arrows")
	assert_false(next.visible)
	previous.pressed.emit()
	assert_eq(panel.editing(),"cats")
	next.pressed.emit()
	assert_eq(panel.editing(),"target:lumi")
	assert_lt(panel._who_btns[0].size.x,130.0)
	assert_lt(panel._tab_scroll.size.x,panel.size.x-95.0)
	panel._rail.get_parent().size.x = 260
	await wait_process_frames(3)
	assert_true(previous.is_visible_in_tree(), "too narrow for all of them: the arrows come")
	assert_true(next.is_visible_in_tree())
	await wait_process_frames(2)

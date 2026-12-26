extends GutTest
## QA fixes batch C ([ui2] Haggle's trade is gone): stat breakdown base for robot stats, detector range
## stat, goal titles fitting the HUD goals card.

var _parts: Array
var _flags: Dictionary
var _upgrades: Dictionary


func before_each() -> void:
	_parts = GameState.parts.duplicate(true)
	_flags = GameState.flags.duplicate(true)
	_upgrades = GameState.upgrades.duplicate(true)
	GameState.parts = []
	GameState.upgrades = {}
	for rid: String in Economy.robot_order:
		GameState.flags.erase("tier_" + rid)


func after_each() -> void:
	GameState.parts = _parts
	GameState.flags = _flags
	GameState.upgrades = _upgrades


func test_stat_breakdown_base_for_robot_stats() -> void:
	var rid: String = Economy.robot_order[0]
	var stats: Dictionary = Economy.robots[rid].get("stats", {})
	var stat_name: String = str(stats.keys()[0])
	var sid: String = "%s.%s" % [rid, stat_name]
	assert_almost_eq(Economy.base_stat(sid), float(stats[stat_name]), 0.0001)
	var rows: Array[Dictionary] = Economy.stat_breakdown(sid)
	assert_eq(rows[0]["text"], Economy._fmt_stat(float(stats[stat_name])))
	assert_true(str(rows[0]["source"]).begins_with("Base"))
	assert_eq(Economy.stat_breakdown("capacity")[0]["source"], "Base value")


func test_detector_range_is_a_real_stat() -> void:
	assert_eq(str(Economy.upgrade_defs["detector_range"]["stat"]), "detector_range")
	var dm: float = Designs.mult("detector_range")  # [skins] the worn design's small bonus (Aurora: detector)
	assert_almost_eq(Economy.stat("detector_range", {}), 16.0 * dm, 0.001)
	assert_almost_eq(Economy.stat("detector_range", {"detector_range": 1}), 20.0 * dm, 0.001)


func test_goal_titles_fit_goals_card() -> void:
	var font: Font = UITheme.font()
	var max_w: float = GoalsPanel.ROW_W - 22.0
	var goals: Dictionary = Economy.read_json("res://data/goals.json")
	var list: Array = goals.get("goals", [])
	assert_gt(list.size(), 0)
	for g: Dictionary in list:
		var w: float = font.get_string_size(Objectives.glyphs(str(g["text"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x  # [v9d] as shown: {key} becomes [H]
		assert_lt(w, max_w, "goal '%s' fits the goals card (%.0f px)" % [g["text"], w])


## The workbench opened at the row used last: with a long list the first rows were out of sight.
func test_the_workbench_list_opens_at_the_top() -> void:
	GameState.flags["bench_tier"] = BenchTiers.max_tier()
	GameState.flags["bench_tabs"] = ["patch", "bots", "research", "contracts"]
	var scr := UpgradesScreen.new()
	add_child_autofree(scr)
	scr._set_tab("patch")
	scr.open_screen()
	await wait_physics_frames(3)
	var ld := scr._panel as ListDetail
	var ids: Array = ld._rows.keys()
	var sc := ld._list.get_parent() as ScrollContainer
	assert_gt(ids.size(), 3)
	ld._select(ids[-1])
	sc.ensure_control_visible(ld._rows[ids[-1]])
	await wait_physics_frames(3)
	scr.close_screen()
	await wait_physics_frames(3)
	scr.open_screen()
	await wait_physics_frames(6)
	assert_eq(scr.objective_row(), [], "the goal asks for no row here")
	assert_eq(ld._sel, ids[0], "the first row is chosen")
	assert_eq(sc.scroll_vertical, 0, "and in view")
	scr.close_screen()


func test_upgrades_screen_tab_closes_and_focus_follows_tabs() -> void:
	GameState.flags["bench_tier"] = BenchTiers.max_tier()
	GameState.flags["bench_tabs"] = ["patch", "bots", "research", "contracts"]  # [ui2] all tabs open
	var scr := UpgradesScreen.new()
	add_child_autofree(scr)
	scr._set_tab("patch")
	scr.open_screen()
	await wait_physics_frames(3)
	var owner_: Control = scr.get_viewport().gui_get_focus_owner()
	assert_not_null(owner_, "a control is focused when the screen opens")
	scr._set_tab("research")  # [ui3] a tab with focusable cards (Research is third)
	await wait_physics_frames(3)
	owner_ = scr.get_viewport().gui_get_focus_owner()
	assert_not_null(owner_, "a control is focused after switching to Research")
	if owner_:
		assert_false(owner_.is_queued_for_deletion())
		assert_true(scr._grid.is_ancestor_of(owner_) or scr._list_host.is_ancestor_of(owner_), "focus is inside the research panel")  # [ui7] list tabs float in _list_host
	# Active tab lit ([ui2] holo), the others quiet.
	# [g7] The open tab is bright and the others muted (the look itself is ui/inst.gd).
	assert_eq(scr._tab_buttons[2].get_theme_color("font_color"), Inst.tab_ink(true))
	assert_eq(scr._tab_buttons[0].get_theme_color("font_color"), Inst.tab_ink(false))
	assert_ne(Inst.tab_ink(true), Inst.tab_ink(false), "the open tab reads differently from the others")
	# RB from Upgrades goes to the next tab on screen (Research), per TABS order ([v10pace] Bots is the Bot Bay's own screen).
	scr._tab = "patch"
	var ev := InputEventAction.new()
	ev.action = "ui_tab_next"
	ev.pressed = true
	scr._input(ev)
	assert_eq(scr._tab, "research")  # [ui6] Research follows Upgrades
	scr._set_tab("contracts")
	await wait_physics_frames(2)
	var close := InputEventAction.new()
	close.action = "open_globe"
	close.pressed = true
	scr._input(close)
	assert_false(scr.is_open, "the map key (Tab) closes the workbench from _input")
	EventBus.ui_modal_changed.emit(false)

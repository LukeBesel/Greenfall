extends GutTest
## Drive the workbench's actual Requests tab, including its live row rebuilds.

class Yard extends Node:
	var contracts: Contracts
	var upgrades: UpgradesScreen
	var events: WorldEvents
	var objectives: Objectives
	var patch: Patch
	var hex_levels: HexLevels


class DriveGuide extends Objectives:
	func current() -> Dictionary:
		var work := LaunchJobs.board_job(world.get("contracts") as Contracts, true, "cubes")
		return {"id": "home_drive_5", "_launch_work": work}


var bench: UpgradesScreen
var panel: ContractsPanel
var _save: Dictionary
var _income: Array[Vector2]
var _mouse: Input.MouseMode
var _pointer: bool


func before_each() -> void:
	_save = GameState.to_dict()
	_income = GameState._income_log.duplicate()
	_mouse = Input.mouse_mode
	_pointer = UIFeel.pointer_mode()
	GameState.new_game()
	GameState.flags["requests_unlocked"] = true
	GameState.flags["bench_tier"] = 4
	var slots := Contracts.slots()
	slots.clear()
	for id: String in ["dig_parts", "clean_hexes", "scoop"]:
		slots.append(Contracts.make_offer(Contracts.template(id), 0))
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.contracts = autofree(Contracts.new())
	yard.contracts.world = yard
	yard.contracts._process(0.51)
	GameState.inc_stat("parts_found", slots[0].n)
	GameState.inc_stat("junk_scooped", slots[2].n)
	Contracts.step(Contracts.state(), 0.51, yard.contracts.live_value, yard.contracts.new_offer)
	bench = UpgradesScreen.new()
	yard.upgrades = bench
	bench.fleet = autofree(Fleet.new())
	bench.fleet.world = yard
	bench._tab = "contracts"
	yard.add_child(bench)
	bench.open_screen()
	panel = bench._panel as ContractsPanel
	await wait_process_frames(4)


func after_each() -> void:
	if bench.is_open:
		bench.close_screen()
	Input.mouse_mode = _mouse
	if UIFeel.get_feel():
		UIFeel.get_feel().pointer = _pointer
	GameState.from_dict(_save)
	GameState._income_log = _income


func _button(i: int) -> Button:
	return panel._row_refs[i].btn


func _press(event: InputEvent) -> void:
	for down: bool in [true, false]:
		var edge := event.duplicate() as InputEvent
		edge.set("pressed", down)
		get_viewport().push_input(edge, true)
		await get_tree().process_frame
		await get_tree().process_frame


func test_enter_then_pad_claim_each_ready_request_once() -> void:
	assert_eq(Contracts.slots()[1].state, "active", "offers start without a manual accept")
	assert_eq(get_viewport().gui_get_focus_owner(), _button(0))
	var parts := GameState.get_currency("parts").to_float()
	var amount := float(Contracts.slots()[0].parts)
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	await _press(key)
	assert_eq(Contracts.done_total(), 1)
	assert_eq(GameState.get_currency("parts").to_float(), parts + amount)
	assert_eq(get_viewport().gui_get_focus_owner(), _button(2), "skip the active request")
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	await _press(accept)
	assert_eq(Contracts.done_total(), 2)
	assert_eq(get_viewport().gui_get_focus_owner(), bench._close_btn)
	assert_true(bench.is_open, "the same press must not close the workbench")
	Contracts.slots()[0].wait = 0.0
	panel._contracts()._process(0.51)
	await wait_process_frames(4)
	assert_eq(Contracts.slots()[0].state, "active", "the replacement also starts automatically")
	assert_eq(get_viewport().gui_get_focus_owner(), bench._close_btn, "new requests leave Close focused")


func test_opening_for_the_drive_focuses_the_cube_claim_and_leaves_parts_available() -> void:
	var yard := panel.world as Yard
	yard.objectives = autofree(DriveGuide.new())
	yard.objectives.world = yard
	bench.close_screen()
	bench.open_screen()
	await wait_process_frames(4)
	assert_eq(bench.objective_row(), ["contracts", "claim"])
	assert_eq(get_viewport().gui_get_focus_owner(), _button(2), "the drive card names cubes")
	var parts := GameState.get_currency("parts").to_float()
	var cubes := GameState.get_currency("cubes").to_float()
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	await _press(accept)
	assert_gt(GameState.get_currency("cubes").to_float(), cubes)
	assert_eq(GameState.get_currency("parts").to_float(), parts)
	assert_eq(Contracts.done_total(), 1)
	assert_eq(get_viewport().gui_get_focus_owner(), _button(0))
	assert_eq(Contracts.slots()[0].state, "done")


func test_one_direction_recovers_lost_focus_without_claiming_or_skipping_a_reward() -> void:
	var count := Contracts.done_total()
	for direction: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT]:
		_button(0).release_focus()
		assert_null(get_viewport().gui_get_focus_owner())
		var edge := InputEventJoypadButton.new()
		edge.button_index = direction
		await _press(edge)
		assert_eq(get_viewport().gui_get_focus_owner(), _button(0), "recover the first claim")
	_button(0).release_focus()
	var key := InputEventKey.new()
	key.keycode = KEY_DOWN
	await _press(key)
	assert_eq(get_viewport().gui_get_focus_owner(), _button(0))
	await _press(key)
	assert_eq(get_viewport().gui_get_focus_owner(), _button(2), "normal navigation resumes")
	assert_eq(Contracts.done_total(), count)
	assert_true(bench.is_open)


func test_dpad_and_mouse_keep_the_selected_request_through_live_changes() -> void:
	var down := InputEventJoypadButton.new()
	down.button_index = JOY_BUTTON_DPAD_DOWN
	await _press(down)
	assert_eq(get_viewport().gui_get_focus_owner(), _button(2), "skip the unfinished row")
	GameState.inc_stat("hexes_cleaned", Contracts.slots()[1].n)
	var contracts := panel._contracts()
	Contracts.step(Contracts.state(), 0.51, contracts.live_value, contracts.new_offer)
	await wait_process_frames(4)
	assert_eq(get_viewport().gui_get_focus_owner(), _button(2), "another request finishing keeps the selection")
	# Wait for the real screen entrance and the new row to finish layout.
	# On a fast headless run four process frames can take just a few ms.
	await wait_until(func() -> bool: return bench._frame.scale == Vector2.ONE, 2.0)
	var claim := _button(1)
	assert_true(UIFeel.screen_rect(claim).has_area(), "the selected reward is in view")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = UIFeel.screen_rect(claim).get_center()
	click.global_position = click.position
	# The test runner's log covers the center of the viewport.
	var overlay := get_tree().root.get_node_or_null("GutRunner/GutLayer") as CanvasLayer
	var visible_before: bool = overlay and overlay.visible
	if overlay:
		overlay.visible = false
	var move := InputEventMouseMotion.new()
	move.position = click.position
	move.global_position = click.position
	move.relative = click.position - get_viewport().get_mouse_position()
	get_viewport().push_input(move, true)
	await get_tree().process_frame
	var hovered := get_viewport().gui_get_hovered_control()
	assert_true(hovered == claim or (hovered != null and claim.is_ancestor_of(hovered)),
		"the live pointer must reach the visible reward before clicking, got %s" % hovered)
	await _press(click)
	if overlay:
		overlay.visible = visible_before
	assert_eq(Contracts.done_total(), 1)
	assert_eq(Contracts.slots()[1].state, "wait")
	assert_eq(get_viewport().gui_get_focus_owner(), _button(2), "claim the next ready row")


func test_live_reward_matches_the_amount_paid_after_income_changes() -> void:
	GameState.add_currency("cubes", BigNum.from_float(5000.0))
	panel._process(0.51)
	var amount := WorldEvents.progress_cubes(float(Contracts.slots()[2].income_s))
	var row := _button(2).get_parent()
	var labels: Array[String] = []
	for label: Label in row.find_children("*", "Label", true, false):
		labels.append(label.text)
	assert_has(labels, Settings.fmt(BigNum.from_float(amount)), "the cube reward reflects current income")
	var before := GameState.get_currency("cubes").to_float()
	_button(2).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_almost_eq(GameState.get_currency("cubes").to_float(), before + amount, 0.001)


func test_simultaneous_jobs_announce_once_and_keep_every_claim() -> void:
	var c := panel._contracts()
	var slots := Contracts.slots()
	GameState.flags.has_baler = true
	for k in 3:
		slots[k] = Contracts.make_offer(Contracts.template(["team_press", "clean_hexes", "scoop"][k]), 0)
		Contracts.accept_slot(slots[k], c.live_value(slots[k]))
	GameState.inc_stat("robot_bales", 5)
	GameState.inc_stat("cubes_made", 3)
	GameState.inc_stat("hexes_cleaned", slots[1].n)
	GameState.inc_stat("junk_scooped", slots[2].n)
	watch_signals(EventBus)
	c._process(0.51)
	assert_signal_emit_count(EventBus, "toast", 1)
	var original := panel._rows.get_children()
	panel.refresh()
	for k in 3:
		assert_false(_button(k).disabled)
		assert_gt(c.claim(k), 0.0)
		assert_eq(c.claim(k), 0.0)
	assert_eq(Contracts.done_total(), 3)
	# Rows removed from the live panel are freed at frame end.
	panel.refresh()
	await wait_process_frames(2)
	for row in original:
		assert_false(is_instance_valid(row), "each original card was released after the board updated")
	assert_eq(panel._rows.get_child_count(), slots.size())
	for k in 3:
		assert_false(_button(k).visible, "claimed rewards stay claimed")
	bench.close_screen()
	bench._tab = "contracts"
	bench.open_screen()
	await wait_process_frames(2)
	panel = bench._panel as ContractsPanel
	assert_not_null(panel)
	if panel != null:
		assert_eq(panel._rows.get_child_count(), 3)
		for k in 3:
			assert_false(_button(k).visible, "the bench remembers each claimed job")


func test_perfect_job_teaches_the_fitted_press_then_follows_the_actual_device() -> void:
	var pad := Settings.last_input_pad
	var prior := CradleMode.profile
	var writing := CradleMode.persist
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.persist = false
	GameState.upgrades["baler"] = 1
	GameState.upgrades["auto_compactor"] = 1
	var job := Contracts.make_offer(Contracts.template("perfect_bales"), 0)
	Contracts.slots()[1] = job
	Contracts.accept_slot(job, 0.0)
	panel.refresh()
	assert_true(panel._sort_hint.visible)
	assert_string_contains(panel._sort_hint.text, "Auto Bale")
	assert_string_contains(panel._sort_hint.text, "Upgrades")
	assert_true(Pace.automatic_press(), "reading a job leaves the choice to the player")
	assert_true(Pace.set_automatic_press(false))
	for on_pad: bool in [false, true]:
		Settings.last_input_pad = on_pad
		panel.refresh()
		assert_string_contains(panel._sort_hint.text, Settings.glyph("cube"))
		assert_string_contains(panel._sort_hint.text, "Perfect")
		assert_false("Auto Bale" in panel._sort_hint.text or "{" in panel._sort_hint.text)
	GameState.stats["perfect_cubes"] = job.n
	panel.refresh()
	assert_string_contains(panel._sort_hint.text, "Pure", "return to the first sorting lesson")
	GameState.stats["pure_cubes"] = 1
	panel.refresh()
	assert_false(panel._sort_hint.visible)
	CradleMode.profile = prior
	CradleMode.persist = writing
	Settings.last_input_pad = pad
	await wait_process_frames(2)


func test_metal_job_uses_the_current_scan_and_press_bindings_until_the_last_bale() -> void:
	var pad := Settings.last_input_pad
	var style := Settings.glyph_style
	GameState.upgrades["baler"] = 1
	GameState.stats["pure_cubes"] = 1
	Glim.set_found()
	var job := Contracts.make_offer(Contracts.template("metal_bales"), Contracts.tier_for(1200))
	Contracts.slots()[1] = job
	panel.refresh()
	assert_false(panel._sort_hint.visible, "a pending offer does not ask for metal")
	Contracts.accept_slot(job, 0.0)
	var lines: Array[String] = []
	for family: int in [PadGlyphs.Style.AUTO, PadGlyphs.Style.XBOX, PadGlyphs.Style.PLAYSTATION]:
		Settings.last_input_pad = family != PadGlyphs.Style.AUTO
		Settings.glyph_style = family
		panel.refresh()
		var line := panel._sort_hint.text
		assert_true(panel._sort_hint.visible)
		assert_string_contains(line, Settings.glyph("glim_scan"))
		assert_string_contains(line, Settings.glyph("cube"))
		assert_false("{" in line or line in lines, "each device gets the correct live glyphs")
		lines.append(line)
	Settings.last_input_pad = pad
	Settings.glyph_style = style
	GameState.stats["ev_metal_bales"] = job.n
	panel.refresh()
	assert_false(panel._sort_hint.visible, "no obsolete instructions before the next board update")
	await wait_process_frames(2)  # Let the replaced cards finish queue_free().

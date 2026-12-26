extends GutTest
## Real page rebuilds and the focus the pad sees after deferred calls run.

var _keep: Array


func before_each() -> void:
	_keep = [GameState.flags, GameState.stats, GameState.upgrades, GameState.world,
		GameState.districts, GameState.current_hub, GameState.currencies,
		CradleMode.profile, CradleMode.persist, CradleMode.unsaved, get_tree().paused, Input.mouse_mode]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {"songs": {"found": ["sunbaked"], "first_cd": true}}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	GameState.currencies = {}
	get_tree().paused = false


func after_each() -> void:
	GameState.flags = _keep[0]
	GameState.stats = _keep[1]
	GameState.upgrades = _keep[2]
	GameState.world = _keep[3]
	GameState.districts = _keep[4]
	GameState.current_hub = _keep[5]
	GameState.currencies = _keep[6]
	CradleMode.profile = _keep[7]
	CradleMode.persist = _keep[8]
	CradleMode.unsaved = _keep[9]
	get_tree().paused = _keep[10]
	Input.mouse_mode = _keep[11]


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _take(bridge: ArkBridge, index: int) -> Button:
	var choices := bridge._heir_box.get_child(index).find_children("*", "Button", true, false)
	return choices[0] as Button if not choices.is_empty() else null


func test_ark_keeps_the_pick_then_moves_to_the_next_row_then_back() -> void:
	var bridge := ArkBridge.new()
	add_child_autofree(bridge)
	CradleMode.profile["unlocked"] = true
	CradleMode.worlds().append(WorldGen.make(1))
	Homeward.state()["picks"] = 3
	var second: Dictionary = CradleMode.heirloom_defs()[1]
	CradleMode.profile["heirlooms"][second["id"]] = int(second["max"]) - 2
	# Open the real rows without banking this world's progress.
	bridge.is_open = true
	bridge._root.visible = true
	bridge._rebuild()
	var take := _take(bridge, 1)
	assert_not_null(take)
	if not take:
		return
	take.grab_focus()
	for expected: int in [1, 2]:
		take.pressed.emit()
		await _settle()
		take = _take(bridge, expected)
		assert_not_null(take)
		if not take:
			return
		assert_true(take.has_focus(), "Keep the same pick until full, then prefer the next row")
	assert_null(_take(bridge, 1))
	assert_eq(Homeward.picks(), 1)
	take.pressed.emit()
	await _settle()
	assert_eq(Homeward.picks(), 0)
	assert_ne(bridge._first, bridge._back, "Travel is available")
	assert_true(bridge._back.has_focus(), "The next press must not start travel")


func test_keepsakes_focus_matches_the_marked_disc_after_open_and_rebuild() -> void:
	YardBuilds.mark_built("radio")
	var host := Node.new()
	add_child_autofree(host)
	var panel := ExtrasPanel.new()
	panel.name = "ExtrasPanel"
	panel.world = host
	host.add_child(panel)
	Radio.st()["song"] = "sunbaked"
	panel.open_panel("radio")
	await _settle()
	var active := get_viewport().gui_get_focus_owner() as Button
	assert_true(active != null and active.text.contains(tr(Tunes.title("sunbaked"))))
	assert_eq(active, panel._first)
	Radio.st()["song"] = Tunes.SHUFFLE
	panel._rebuild()
	await _settle()
	var shuffle := get_viewport().gui_get_focus_owner() as Button
	assert_true(shuffle != null and shuffle.text.contains(tr("Shuffle")))
	assert_eq(shuffle, panel._first)
	panel.close_panel()


func test_same_frame_disc_prompt_keeps_focus_and_cancel_returns_to_the_disc() -> void:
	assert_true(Tunes.hold("dune_caravan"))
	var picker := TunesPicker.new()
	add_child_autofree(picker)
	picker.open()
	await _settle()
	picker._case.pressed.emit()
	var item := picker.row("dune_caravan")
	assert_not_null(item)
	if item:
		# Press before the case tab's deferred initial focus.
		item.pressed.emit()
		assert_true(picker._confirm.visible)
		await _settle()
		assert_true(picker._confirm.has_focus())
		picker._disarm()
		assert_true(item.has_focus())
		assert_has(Tunes.held(), "dune_caravan")
	picker.close()

extends GutTest
## Visit every shown button from the page's initial focus using the same four actions
## as a d-pad. The route finder never moves focus or calls a button's handler.

const MOVES := ["ui_left", "ui_up", "ui_right", "ui_down"]  # Side order

class Yard extends Node:
	var fleet: Fleet


var _keep: Array
var _panel: ExtrasPanel
var _yard: Yard


func before_each() -> void:
	_keep = [GameState.flags, GameState.stats, GameState.world, GameState.districts, GameState.current_hub,
		GameState.currencies, GameState.orbit, CradleMode.profile, CradleMode.persist, CradleMode.unsaved,
		TreasureShelf.shown, TreasureShelf.selected, Tunes.file_override, get_tree().paused, Input.mouse_mode]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	GameState.currencies = {}
	GameState.orbit = {}
	Tunes.file_override = {}
	_yard = Yard.new()
	add_child_autofree(_yard)
	_panel = ExtrasPanel.new()
	_panel.world = _yard
	_yard.add_child(_panel)


func after_each() -> void:
	_panel.close_panel()
	GameState.flags = _keep[0]
	GameState.stats = _keep[1]
	GameState.world = _keep[2]
	GameState.districts = _keep[3]
	GameState.current_hub = _keep[4]
	GameState.currencies = _keep[5]
	GameState.orbit = _keep[6]
	CradleMode.profile = _keep[7]
	CradleMode.persist = _keep[8]
	CradleMode.unsaved = _keep[9]
	TreasureShelf.shown = _keep[10]
	TreasureShelf.selected = _keep[11]
	Tunes.file_override = _keep[12]
	get_tree().paused = _keep[13]
	Input.mouse_mode = _keep[14]


func _settle() -> void:
	for i: int in 3:  # Deferred focus, layout, then MenuNav's disabled-button check.
		await get_tree().process_frame


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func _press(action: String) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		event.strength = 1.0 if down else 0.0
		get_viewport().push_input(event, true)


func _path_to(goal: Control) -> Array:
	var first := _focus()
	if first == null:
		return []
	var visit: Array[Control] = [first]
	var paths := {}
	paths[first] = []
	while not visit.is_empty():
		var c: Control = visit.pop_front()
		if c == goal:
			return paths[c]
		for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			if c is HSlider and side in [SIDE_LEFT, SIDE_RIGHT]:
				continue
			if c.get_focus_neighbor(side).is_empty():
				continue  # Require a path even if scrolling changes the geometric neighbours.
			var n := c.find_valid_focus_neighbor(side)
			if n and not paths.has(n) and _panel._root.is_ancestor_of(n) and not MenuNav._dead(n):
				paths[n] = paths[c] + [MOVES[side]]
				visit.append(n)
	return []


func _visit(goal: Control) -> void:
	for step: String in _path_to(goal):
		_press(step)
	assert_eq(_focus(), goal, _panel.tab + " " + str(goal.name))


func _walk_page() -> void:
	var count := 0
	for b: Button in _panel._root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			_visit(b)
			count += 1
	assert_gt(count, 1, _panel.tab)


func _shot(hub: int, kind: String) -> void:
	var path := "album-%d-%s" % [hub, kind]
	PhotoAlbum.entry(hub)[kind] = path
	_panel._tex_cache["district/" + path] = ImageTexture.create_from_image(Image.create(8, 4, false, Image.FORMAT_RGB8))


func _photos(count: int) -> void:
	for i: int in count:
		PhotoAlbum.st()["photos"].append({"src": "", "thumb": "", "unix": float(i)})


func test_before_only_all_three_reasons_are_stops_and_none_can_be_selected() -> void:
	_shot(0, "before")
	_panel.open_panel("album")
	await _settle()
	var base := _focus()
	for m: String in PhotoAlbum.MILESTONES:
		_press("ui_right")
		await _settle()
		var lock := _focus() as Button
		assert_not_null(lock)
		if not lock:
			return
		assert_string_contains(lock.text, PhotoAlbum.milestone_name(m))
		assert_true(lock.disabled)
		assert_false(MenuNav._dead(lock))
		assert_eq(lock.tooltip_text, _panel._milestone_hint(m))
		_press("ui_accept")
		lock.pressed.emit()  # Even direct signal delivery must not switch pictures or rebuild.
		await _settle()
		assert_eq(_focus(), lock)
		assert_eq(_panel._album_kind, "")
		assert_null(_panel._slider)
	for m: String in PhotoAlbum.MILESTONES:
		_press("ui_left")
	assert_eq(_focus(), base)
	_walk_page()


func test_slider_keeps_both_arrows_and_a_lost_file_keeps_its_explanation() -> void:
	_shot(0, "before")
	_shot(0, "m50")
	PhotoAlbum.entry(0)["m50_unix"] = 30.0
	PhotoAlbum.entry(0)["base5"] = "res://tests/no_such_album_picture.jpg"
	_panel.open_panel("album")
	await _settle()
	assert_not_null(_panel._slider)
	if not _panel._slider:
		return
	assert_eq(_focus(), _panel._slider)
	_press("ui_right")
	assert_gt(_panel._view.split, 0.5)
	_press("ui_left")
	assert_almost_eq(_panel._view.split, 0.5, 0.001)
	_press("ui_down")
	_press("ui_right")
	_press("ui_right")
	_press("ui_accept")
	await _settle()
	assert_eq(_panel._album_kind, "base5", "a saved photograph whose file was lost still opens")
	assert_null(_panel._slider)
	var missing := false
	for label: Label in _panel._body.find_children("*", "Label", true, false):
		if label.text == tr("This picture is missing. You can still take your own in photo mode."):
			missing = true
	assert_true(missing)
	_walk_page()


func test_scrolled_bases_odd_thumbnail_row_and_every_visible_tab() -> void:
	for i: int in 10:
		_shot(i, "before")
	_photos(11)
	YardBuilds.mark_built("nursery")
	YardBuilds.mark_built("radio")
	GameState.flags["treasures"] = ["seed_tin"]
	_panel.open_panel("album")
	await _settle()
	assert_eq(ExtrasPanel.open_tabs().size(), 4)
	_walk_page()


func test_only_personal_photos_open_on_the_newest_and_keep_the_chosen_thumbnail() -> void:
	YardBuilds.mark_built(CameraBot.ID)
	_photos(3)
	_panel.open_panel("album")
	await _settle()
	assert_eq(_panel._album_photo, 2)
	assert_eq(_focus(), _panel._first)
	_press("ui_right")
	_press("ui_accept")
	await _settle()
	assert_eq(_panel._album_photo, 1)
	assert_eq(_focus(), _panel._first)
	_walk_page()
	_photos(12)
	_panel._rebuild()
	await _settle()
	assert_eq(_panel._album_photo, 14, "an older choice left the visible grid")
	assert_eq(_panel._body.find_children("*", "Button", true, false).size(), 12)
	_walk_page()


func test_treasure_worlds_cards_and_completed_set_letter() -> void:
	# Rime has three grids as well as a world picker and the set letter.
	var found := ["seed_tin", "ri_iced_spoon"]
	for d: Dictionary in Treasures.list("rime"):
		found.append(d["id"])
	GameState.flags["treasures"] = found
	TreasureShelf.shown = "rime"
	TreasureShelf.selected = ""
	_panel.open_panel("treasures")
	await _settle()
	assert_true(Treasures.set_done("rime"))
	assert_eq(_panel._body.find_children("*", "GridContainer", true, false).size(), 3)
	assert_eq(_panel._body.get_child(1).find_children("*", "Button", true, false).size(), 1)
	_walk_page()


func test_a_locked_disc_has_a_stop_but_cannot_change_the_song() -> void:
	YardBuilds.mark_built("radio")
	for song: Dictionary in Tunes.songs():
		Tunes.file_override[song["id"]] = true
	GameState.flags["songs"] = {"found": ["sunbaked"], "first_cd": true}
	Radio.st()["song"] = "sunbaked"
	_panel.open_panel("radio")
	await _settle()
	_walk_page()
	var missing := ""
	for id: String in Tunes.listed():
		if not Tunes.is_found(id):
			missing = ExtrasCdList._locked_text(id)
			break
	assert_ne(missing, "")
	for b: Button in _panel._body.find_children("*", "Button", true, false):
		if b.text == missing:
			_visit(b)
			_press("ui_accept")
			assert_eq(Radio.playing(), "sunbaked")
			assert_eq(_focus(), b)
			return
	fail_test("No locked disc row")


func test_a_young_high_tier_robot_can_be_read_but_cannot_retire() -> void:
	YardBuilds.mark_built("nursery")
	_yard.fleet = autofree(Fleet.new())
	for tier: int in [3, 0]:
		var robot := Robot.new()
		robot.tier = tier
		robot.robot_name = "Unit-%d" % tier
		_yard.fleet.add_child(robot)
		Nursery.service()[robot.robot_name] = 0.0
	_panel.open_panel("nursery")
	await _settle()
	assert_not_null(_panel._first)
	assert_eq(_focus(), _panel._first)
	_press("ui_accept")
	assert_eq(_panel._confirm, "")
	assert_eq(Nursery.count(), 0)
	assert_eq(_yard.fleet.robot_total(), 2)
	_walk_page()

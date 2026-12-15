extends GutTest
## [hud2] Layout and pad gaps: the pause menu fits a short screen (UI scale 1.5) with its key strip
## clear of it, a long world prompt wraps inside its width, Glim's panel gives a pad player every
## reason on a fresh game, and a photo-mode drag turns the same at any UI scale. The game-wide
## checks are `--ui-audit` (tools/ui_audit_run.gd) and `--pad-audit` (tools/pad_audit.gd).

var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _scale0: float
var _size0: Vector2i


func before_each() -> void:
	_size0 = get_tree().root.size
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_scale0 = Settings.ui_scale


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats
	Settings.ui_scale = _scale0
	Settings.apply_ui_scale()
	Settings.invert_y = false
	get_tree().root.size = _size0
	get_tree().paused = false


# --- Pause menu -----------------------------------------------------------------------------

func _check_pause(pm: PauseMenu, what: String) -> void:
	var view: Rect2 = pm.get_viewport().get_visible_rect()
	var panel: PanelContainer = pm.get("_panel")
	var pr: Rect2 = panel.get_global_rect()
	assert_true(view.grow(1.0).encloses(pr), "%s: the menu %s fits the screen %s" % [what, pr, view.size])
	for b: Button in pm.get("_buttons"):
		if b.is_visible_in_tree() and not (pm.get("_scroll") as ScrollContainer).vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			assert_true(view.grow(1.0).encloses(b.get_global_rect()), "%s: %s on screen" % [what, b.text])
	var keys: Control = pm.get("_center_keys")
	if keys.visible:
		var hints: Control = pm.get("_hints")
		var kr: Rect2 = hints.get_global_rect()
		assert_true(view.grow(1.0).encloses(kr), "%s: the key strip %s stays on screen %s" % [what, kr, view.size])
		assert_false(kr.intersects(pr), "%s: the key strip %s clears the menu %s" % [what, kr, pr])


func test_pause_menu_fits_every_scale_and_its_keys_never_overlap() -> void:
	var host := Node.new()
	add_child_autofree(host)
	var pm := PauseMenu.new()
	host.add_child(pm)
	get_tree().root.size = Vector2i(1280, 720)  # headless has no real window (a bogus square)
	await wait_process_frames(1)
	# _fit runs on an idle frame. Several physics ticks can elapse before the next layout.
	pm.open_menu()
	for late: bool in [false, true]:
		if late:  # every entry a late game can show
			for b: Button in pm.get("_buttons"):
				b.visible = true
		for sc: float in [1.0, 1.25, 1.5, 0.8, 1.5]:
			Settings.ui_scale = sc
			Settings.apply_ui_scale()
			await wait_process_frames(3)
			_check_pause(pm, "scale %.2f%s" % [sc, " late" if late else ""])
	Settings.ui_scale = 1.5
	Settings.apply_ui_scale()
	await wait_process_frames(3)
	assert_gt(int(pm.fit_state()["level"]) + (1 if pm.fit_state()["scrolls"] else 0), 0, "a short screen packs or scrolls the long menu")
	if pm.fit_state()["scrolls"]:
		var sc: ScrollContainer = pm.get("_scroll")
		var sep: float = float((pm.get("_btn_box") as Control).get_theme_constant("separation"))
		var row: float = (pm.get("_first") as Control).get_combined_minimum_size().y + sep
		assert_almost_eq(fposmod(sc.custom_minimum_size.y + sep, row), 0.0, 0.5, "the list's window shows whole buttons")
	assert_false(bool(pm.fit_state()["keys"]), "no key strip where it can't clear the long menu")
	Settings.ui_scale = 1.0
	Settings.apply_ui_scale()
	for b: Button in pm.get("_buttons"):
		b.visible = b == pm.get("_first") or b.text == tr("Settings") or b.text == tr("Quit")
	await wait_process_frames(3)
	assert_eq(int(pm.fit_state()["level"]), 0, "full size where it fits")
	assert_true(bool(pm.fit_state()["keys"]), "the key strip shows under a short menu on a 720p screen")
	pm.close_menu()


func test_key_strip_wraps_to_its_room() -> void:
	var k := KeyHints.new(KeyHints.Mode.PAUSE)
	add_child_autofree(k)
	await wait_physics_frames(2)
	var one: float = k.height_at(KeyHints.PAUSE_W)
	var two: float = k.height_at(360.0)
	assert_gt(two, one + 10.0, "narrower: more rows, taller")
	k.wrap_w = 360.0
	await wait_physics_frames(2)
	assert_lte(k.get_combined_minimum_size().x, 360.0 + k.get_theme_stylebox("panel").get_minimum_size().x + 1.0, "the strip wraps at its room")
	assert_almost_eq(k.size.y, two, 2.0, "height_at() predicts the laid-out height")


# --- World prompt ---------------------------------------------------------------------------

func test_long_prompt_wraps_inside_its_width() -> void:
	var w := WorldPrompt.make(16)
	add_child_autofree(w)
	await wait_physics_frames(1)
	w.set_process(false)
	w.max_w = 420.0
	var long: String = "E   Wake the Tower Crane by the old harbour wall  (40 cubes · 12 parts)"
	var m: Dictionary = w.measure(long)
	assert_eq(int(m["lines"]), 2, "two lines")
	assert_lte(float(m["w"]), 420.0, "never wider than its width")
	assert_eq(int(w.measure("E   open locker")["lines"]), 1, "a short prompt stays one line")
	w.text = long
	for i: int in 20:
		w._process(0.02)
	assert_eq(w.line_count(), 2)
	assert_lte(w.custom_minimum_size.x, 420.0)
	assert_gt(w.custom_minimum_size.y, w.line_h() * 1.5, "the label is two lines tall")
	var lines: Array = w._lay["lines"]
	assert_eq(str(lines[0][0][0]), "glyph", "the key leads")
	assert_almost_eq(float(lines[1][0][2]), float(w._lay["indent"]), 0.5, "the words wrap under the first word")
	var text: String = ""
	for ln: Array in lines:
		for it: Array in ln:
			if it[0] == "text":
				text += str(it[1]) + " "
	assert_eq(text.strip_edges().replace("  ", " "), long.substr(4).replace("  ", " "), "every word, in order, nothing cut")
	var cjk: Dictionary = w.measure("E   " + "清理这里的六边形以唤醒塔吊".repeat(4))
	assert_gte(int(cjk["lines"]), 2, "text with no spaces breaks too")
	assert_lte(float(cjk["w"]), 420.0)
	w.max_w = 1000.0
	w._process(0.02)
	assert_eq(w.line_count(), 1, "room again: one line")


# --- Glim's panel ---------------------------------------------------------------------------

func _press(btn: JoyButton) -> void:
	# A single tap. On a loaded machine two physics frames between these edges
	# can outlast MenuNav.FIRST_REPEAT, which legitimately advances an extra row.
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = btn
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await get_tree().process_frame
	await get_tree().process_frame


func test_glim_panel_gives_a_pad_every_reason() -> void:
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	GameState.flags = {}
	GameState.stats = {}
	Glim.dev_all = false
	var host := Node.new()
	add_child_autofree(host)
	var player := TunesPicker.new()
	player.name = "TunesPicker"
	host.add_child(player)
	var gp := GlimPanel.new()
	gp.world = host
	add_child_autofree(gp)
	await wait_physics_frames(1)
	gp.open_panel()
	await wait_physics_frames(3)
	var tracks: VBoxContainer = gp.get("_tracks")
	var gear: Button = gp.get("_gear")
	assert_false(gear.is_visible_in_tree(), "Juno isn't here to open settings yet")
	var btns: Array[Node] = tracks.find_children("Buy_*", "Button", true, false)
	assert_gt(btns.size(), 1)
	for b: Node in btns:
		assert_true((b as Button).disabled, "a fresh game: nothing to buy")
		assert_ne((b as Button).tooltip_text, "", "%s says why it can't be pressed" % b.name)
	assert_eq(get_viewport().gui_get_focus_owner(), btns[0], "the focus starts on the first row")
	for i: int in range(1, btns.size() + 2):
		await _press(JOY_BUTTON_DPAD_DOWN)
		var f: Control = get_viewport().gui_get_focus_owner()
		assert_true(f != null and gp.is_ancestor_of(f), "the focus stays on the panel")
		assert_eq(f, btns[mini(i, btns.size() - 1)], "tap %d reaches the next locked row, stopping at the bottom" % i)
	for i: int in range(btns.size() - 2, -1, -1):
		await _press(JOY_BUTTON_DPAD_UP)
		assert_eq(get_viewport().gui_get_focus_owner(), btns[i], "up returns through row %d" % i)
	gp.close_panel()
	# Glim found and one track affordable: the focus starts on what can be bought.
	Glim.st()["found"] = true
	GameState.add_currency("cubes", BigNum.from_float(1.0e9))
	GameState.add_currency("parts", BigNum.from_float(1.0e9))
	gp.open_panel()
	await wait_physics_frames(3)
	var f2: Button = get_viewport().gui_get_focus_owner() as Button
	assert_not_null(f2)
	assert_false(f2.disabled, "the first thing that can be bought")
	assert_true(gear.is_visible_in_tree())
	assert_eq(gear.focus_mode, Control.FOCUS_ALL)
	gear.pressed.emit()
	await wait_physics_frames(3)
	assert_false(gp.is_open)
	assert_true(player.is_open, "the upgrade panel leads straight to the same Juno player as N")
	assert_false(get_tree().paused, "the world runs behind Juno")
	player.close()
	await get_tree().process_frame


func test_juno_wallet_and_lantern_price_after_purchase_at_720p() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	Settings.ui_scale = 1.5
	Settings.apply_ui_scale()
	GameState.currencies = {"cubes": BigNum.from_float(320.75), "parts": BigNum.from_float(8.75)}
	GameState.flags = {}
	GameState.stats = {}
	Glim.dev_all = false
	Glim.st()["found"] = true
	var gp := GlimPanel.new()
	add_child_autofree(gp)
	gp.open_panel()
	await wait_process_frames(3)
	var lantern := gp._tracks.find_child("Buy_light", true, false) as Button
	assert_false(lantern.disabled)
	Currencies.hud_shows(12.0)  # A sale was still counting up when the game paused.
	lantern.pressed.emit()
	await wait_process_frames(3)
	assert_eq(Glim.tier("light"), 1)
	assert_eq(gp._balances["cubes"].text, L10nFmt.amount("cubes", 260.0))
	assert_eq(gp._balances["parts"].text, L10nFmt.amount("parts", 8.0))
	for cur: String in Currencies.IDS:
		var balance: Label = gp._balances[cur]
		var icon := balance.get_parent().get_child(balance.get_index() - 1) as CurrencyIcon
		assert_eq(icon.currency, cur)
		assert_false(icon.get_global_rect().intersects(balance.get_global_rect()))
	assert_true(gp._root.get_global_rect().grow(1.0).encloses(gp._panel_box.get_global_rect()))
	lantern = gp._tracks.find_child("Buy_light", true, false) as Button
	assert_false(lantern.disabled)
	assert_eq(get_viewport().gui_get_focus_owner(), lantern)
	var price := lantern.get_child(0) as BenchKit.CostRow
	assert_eq(price.get_child(0).currency, "cubes")
	assert_eq(price.get_child(1).text, "260")
	assert_eq(price.get_child(3).currency, "parts")
	assert_eq(price.get_child(4).text, "8")
	assert_true(lantern.tooltip_text.contains(Currencies.cost_text(Glim.next_cost("light"), 1.0, true)))
	for item: Control in price.get_children():
		assert_true(lantern.get_global_rect().grow(1.0).encloses(item.get_global_rect()))
		assert_eq(item.get_mouse_filter_with_override(), Control.MOUSE_FILTER_IGNORE)
	gp.close_panel()


# --- Photo mode -----------------------------------------------------------------------------

func test_photo_drag_turns_the_same_at_any_ui_scale() -> void:
	var at1 := InputEventMouseMotion.new()
	at1.relative = Vector2(24, 10)
	at1.screen_relative = Vector2(24, 10)
	var at15 := InputEventMouseMotion.new()  # UI scale 1.5: the same hand movement, a smaller relative
	at15.relative = Vector2(16, 6.6667)
	at15.screen_relative = Vector2(24, 10)
	assert_eq(PhotoMode.drag_turn(at1), PhotoMode.drag_turn(at15), "screen pixels, like the play camera")
	var t: Vector2 = PhotoMode.drag_turn(at1)
	assert_gt(t.x, 0.0)
	Settings.invert_y = true
	assert_almost_eq(PhotoMode.drag_turn(at1).y, -t.y, 0.00001, "invert Y flips the pitch")
	var code := InputEventMouseMotion.new()  # made in code: relative only
	code.relative = Vector2(24, 10)
	assert_ne(PhotoMode.drag_turn(code), Vector2.ZERO, "still turns")

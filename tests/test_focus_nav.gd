extends GutTest
## [focus] Menu feel (ui/ui_feel.gd and its parts): the one focus ring, the one tooltip, the left
## stick and a held d-pad in menus, slider steps, no stop on a disabled button, the focus coming
## back when a sub-panel closes. Small made-up screens on a menu layer (CanvasLayer 20).

var _layer: CanvasLayer
var _box: VBoxContainer
var _feel: UIFeel


func before_each() -> void:
	UITheme.get_theme()
	await get_tree().process_frame
	await get_tree().process_frame
	_feel = UIFeel.get_feel()
	_layer = CanvasLayer.new()
	_layer.layer = 20
	add_child_autofree(_layer)
	_box = VBoxContainer.new()
	_box.theme = UITheme.get_theme()
	_box.position = Vector2(200, 120)
	_box.custom_minimum_size = Vector2(260, 0)
	_layer.add_child(_box)


func after_each() -> void:
	_release_stick()
	get_tree().paused = false
	if _feel:
		_feel.pointer = true


func _buttons(n: int) -> Array[Button]:
	var out: Array[Button] = []
	for i: int in n:
		var b := Button.new()
		b.text = "Row %d" % i
		b.custom_minimum_size = Vector2(0, 40)
		_box.add_child(b)
		out.append(b)
	return out


func _frames(n: int = 2) -> void:
	for i: int in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func _stick(y: float, x: float = 0.0) -> void:
	for ax: Array in [[JOY_AXIS_LEFT_X, x], [JOY_AXIS_LEFT_Y, y]]:
		var e := InputEventJoypadMotion.new()
		e.device = 0
		e.axis = ax[0]
		e.axis_value = ax[1]
		Input.parse_input_event(e)


func _release_stick() -> void:
	_stick(0.0, 0.0)


func _pad(btn: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = btn
	e.pressed = down
	Input.parse_input_event(e)


func _action(a: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = a
		e.pressed = down
		Input.parse_input_event(e)
	await _frames(2)


func test_the_theme_installs_one_feel_node() -> void:
	assert_not_null(_feel, "UIFeel on the root")
	assert_not_null(_feel.nav, "MenuNav")
	assert_not_null(_feel.ring, "FocusRing")
	assert_not_null(_feel.tip, "TipPanel")
	UITheme.get_theme()
	await _frames(2)
	var n: int = 0
	for c: Node in get_tree().root.get_children():
		if c is UIFeel:
			n += 1
	assert_eq(n, 1, "installed once")
	var t: Theme = UITheme.get_theme()
	assert_true(UIAudit.draws_focus(_theme_button(t)), "a button nobody focused yet still has a focus look (the theme's hairline)")
	assert_true(t.get_stylebox("panel", "TooltipPanel") is StyleBoxEmpty, "Godot's own tooltip is silent")


func _theme_button(t: Theme) -> Button:
	var b := Button.new()
	b.theme = t
	add_child_autofree(b)
	return b


func test_slider_steps_are_sensible() -> void:
	var s := HSlider.new()
	for c: Array in [[0.0, 1.0, 0.05, 0.05], [0.0, 1.0, 0.01, 0.05], [50.0, 90.0, 1.0, 2.0], [-180.0, 180.0, 1.0, 18.0], [0.0, 10.0, 1.0, 1.0]]:
		s.min_value = c[0]
		s.max_value = c[1]
		s.step = c[2]
		assert_almost_eq(MenuNav.slider_step(s), float(c[3]), 0.0001, "range %s..%s step %s" % [c[0], c[1], c[2]])
	s.free()


func test_arrows_move_a_focused_slider_by_its_step() -> void:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = 0.5
	s.custom_minimum_size = Vector2(200, 30)
	_box.add_child(s)
	await _frames(2)
	s.grab_focus()
	await _frames(1)
	await _action("ui_right")
	assert_almost_eq(s.value, 0.55, 0.001, "right: one twentieth")
	await _action("ui_left")
	await _action("ui_left")
	assert_almost_eq(s.value, 0.45, 0.001, "left twice")


func test_stick_moves_focus_and_repeats_while_held() -> void:
	var bs: Array[Button] = _buttons(12)
	await _frames(2)
	bs[0].grab_focus()
	await _frames(1)
	_stick(1.0)
	await _frames(3)
	assert_eq(_focus(), bs[1], "the stick steps at once")
	await _wait(0.25)
	assert_eq(_focus(), bs[1], "no repeat before the first-repeat delay")
	await _wait(0.45)
	var at: int = bs.find(_focus())
	assert_gt(at, 2, "held: it repeats (at row %d)" % at)
	assert_lt(at, 10, "not too fast (at row %d)" % at)
	_release_stick()
	await _frames(2)
	var stop: Control = _focus()
	await _wait(0.3)
	assert_eq(_focus(), stop, "let go: it stops")
	_stick(-1.0)
	await _frames(3)
	var si: int = bs.find(stop)
	assert_eq(_focus(), bs[si - 1] if si > 0 else bs[0], "up the other way")


func test_stick_does_not_repeat_on_the_hud() -> void:
	_layer.layer = 5  # a HUD layer, not a menu
	var bs: Array[Button] = _buttons(6)
	await _frames(2)
	bs[0].grab_focus()
	await _frames(1)
	_stick(1.0)
	await _wait(0.7)
	assert_lte(bs.find(_focus()), 1, "the stick walks Lumi: no repeat outside the menus")


func test_held_dpad_repeats() -> void:
	var bs: Array[Button] = _buttons(12)
	await _frames(2)
	bs[0].grab_focus()
	await _frames(1)
	_pad(JOY_BUTTON_DPAD_DOWN, true)
	await _frames(3)
	assert_eq(_focus(), bs[1], "a d-pad press steps once")
	await _wait(0.6)
	assert_gt(bs.find(_focus()), 2, "held: it repeats")
	_pad(JOY_BUTTON_DPAD_DOWN, false)
	await _frames(2)
	var stop: Control = _focus()
	await _wait(0.3)
	assert_eq(_focus(), stop, "let go: it stops")


func test_held_step_stops_at_the_end_and_a_press_wraps() -> void:
	var bs: Array[Button] = _buttons(4)
	for i: int in bs.size():  # a wrapping list, as the pause menu and the workbench lists are
		bs[i].focus_neighbor_bottom = bs[i].get_path_to(bs[wrapi(i + 1, 0, bs.size())])
		bs[i].focus_neighbor_top = bs[i].get_path_to(bs[wrapi(i - 1, 0, bs.size())])
	await _frames(2)
	bs[0].grab_focus()
	await _frames(1)
	_pad(JOY_BUTTON_DPAD_DOWN, true)
	await _wait(1.0)
	assert_eq(_focus(), bs[3], "held: it runs to the last row and stops there")
	_pad(JOY_BUTTON_DPAD_DOWN, false)
	await _frames(2)
	_pad(JOY_BUTTON_DPAD_DOWN, true)
	await _frames(3)
	_pad(JOY_BUTTON_DPAD_DOWN, false)
	await _frames(2)
	assert_eq(_focus(), bs[0], "a fresh press wraps to the top")


func test_a_step_never_stops_on_a_disabled_button() -> void:
	var bs: Array[Button] = _buttons(3)
	bs[1].disabled = true
	await _frames(2)
	bs[0].grab_focus()
	await _frames(1)
	await _action("ui_down")
	await _frames(2)
	assert_eq(_focus(), bs[2], "down goes past the disabled button")
	bs[2].disabled = true
	bs[0].grab_focus()
	await _frames(1)
	await _action("ui_down")
	await _frames(2)
	assert_eq(_focus(), bs[0], "nothing enabled below: the focus stays")
	bs[1].tooltip_text = "Find 3 shards to unlock it."
	await _action("ui_down")
	await _frames(2)
	assert_eq(_focus(), bs[1], "a disabled button that says why is a stop (its reason shows)")


func test_a_step_from_a_disabled_start_does_not_bounce() -> void:
	var bs: Array[Button] = _buttons(3)
	for b: Button in bs:
		b.disabled = true  # a screen that opens on a dim button, with nothing enabled under it
	await _frames(2)
	bs[0].grab_focus()
	await _frames(1)
	await _action("ui_down")
	await _frames(6)
	assert_eq(_focus(), bs[0], "the focus goes back once and stays")
	var seen: Dictionary = {}
	for i: int in 6:
		await get_tree().process_frame
		seen[_focus()] = true
	assert_eq(seen.size(), 1, "no ping-pong between dim buttons")


func test_focus_comes_back_when_a_sub_panel_closes() -> void:
	var bs: Array[Button] = _buttons(3)
	var sub := VBoxContainer.new()
	_box.add_child(sub)
	var inner := Button.new()
	inner.text = "Inside"
	sub.add_child(inner)
	await _frames(2)
	bs[2].grab_focus()
	await _frames(2)
	inner.grab_focus()
	await _frames(2)
	sub.visible = false  # the sub-panel closes; nothing hands the focus back
	await _frames(5)
	assert_eq(_focus(), bs[2], "back on the button that opened it")


func test_ring_marks_the_focus_on_keys_and_hides_for_the_mouse() -> void:
	var bs: Array[Button] = _buttons(2)
	BenchKit.style_action(bs[1], BenchKit.OK)  # a screen's own white focus box
	await _frames(2)
	_feel.pointer = false
	bs[1].grab_focus()
	await _wait(0.2)
	assert_eq(_feel.ring.target(), bs[1], "the ring is on the focused button")
	assert_eq(_feel.ring.layer, 21, "just above the screen's layer")
	assert_true(bs[1].get_theme_stylebox("focus") is StyleBoxEmpty, "one look: the button's own focus box gives way")
	assert_true(UIAudit.draws_focus(bs[1]), "the layout audit knows the ring draws it")
	_feel.pointer = true
	await _wait(0.4)
	assert_null(_feel.ring.target(), "the mouse in use: no ring")


func test_tooltip_on_the_focused_control_after_a_short_wait() -> void:
	var bs: Array[Button] = _buttons(3)
	bs[1].tooltip_text = TipPanel.text("Scoop size", "Carry more junk per trip.", "40 cubes")
	await _frames(2)
	_feel.pointer = false
	bs[1].grab_focus()
	await _wait(0.2)
	assert_null(_feel.tip.showing(), "not at once")
	await _wait(0.4)
	assert_eq(_feel.tip.showing(), bs[1], "shown for the focused button")
	assert_eq(Array(_feel.tip.tip_lines()), ["Scoop size", "Carry more junk per trip.", "40 cubes"], "title, body, cost")
	var pr: Rect2 = _feel.tip.panel_rect()
	var br: Rect2 = UIFeel.screen_rect(bs[1])
	assert_false(pr.intersects(br.grow(-1.0)), "never on the control: %s vs %s" % [pr, br])
	assert_true(get_viewport().get_visible_rect().encloses(pr), "on the screen")
	assert_lte(pr.size.x, TipPanel.MAX_W + 24.0, "wraps at its width")
	bs[2].grab_focus()
	await _frames(2)
	assert_null(_feel.tip.showing(), "a step hides it")


func test_tooltip_flips_above_at_the_bottom_and_stays_on_screen() -> void:
	var vr: Rect2 = get_viewport().get_visible_rect()
	var b := Button.new()
	b.text = "Low"
	b.tooltip_text = "A long tip that has to wrap because it says rather more than fits on a single line of the panel."
	b.position = Vector2(vr.end.x - 60.0, vr.end.y - 44.0)
	b.size = Vector2(56, 40)
	_layer.add_child(b)
	await _frames(2)
	_feel.pointer = false
	b.grab_focus()
	await _wait(0.6)
	assert_eq(_feel.tip.showing(), b)
	var pr: Rect2 = _feel.tip.panel_rect()
	assert_lt(pr.end.y, b.position.y + 0.5, "above the control at the screen's bottom")
	assert_true(vr.encloses(pr), "inside the screen: %s in %s" % [pr, vr])


func test_a_tip_that_repeats_a_full_label_is_not_shown() -> void:
	var bs: Array[Button] = _buttons(1)
	bs[0].text = "Settings"
	bs[0].tooltip_text = "Settings"
	await _frames(2)
	assert_true(TipPanel.repeats_label(bs[0]), "the label shows in full")
	_feel.pointer = false
	bs[0].grab_focus()
	await _wait(0.6)
	assert_null(_feel.tip.showing(), "no tip that says the label again")
	var cut := Button.new()
	cut.clip_text = true
	cut.text = "A very long translated tab name"
	cut.tooltip_text = cut.text
	cut.custom_minimum_size = Vector2(60, 30)
	cut.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_box.add_child(cut)
	await _frames(2)
	assert_false(TipPanel.repeats_label(cut), "a cut label keeps its tip")


func test_disabled_button_says_why_in_red() -> void:
	var bs: Array[Button] = _buttons(1)
	bs[0].disabled = true
	bs[0].tooltip_text = "Need 12 more cubes."
	await _frames(2)
	_feel.pointer = false
	bs[0].grab_focus()
	await _wait(0.6)
	assert_eq(_feel.tip.showing(), bs[0])
	assert_eq(_feel.tip.tip_lines()[0], "Need 12 more cubes.")
	assert_eq(_feel.tip.line_colors()[0], TipPanel.NO_COL, "the reason in soft red")


func test_tooltip_on_hover() -> void:
	var bs: Array[Button] = _buttons(2)
	bs[0].tooltip_text = "Hover tip"
	await _frames(2)
	_feel.pointer = true
	var at: Vector2 = UIFeel.screen_rect(bs[0]).get_center()
	var mm := InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	mm.relative = Vector2(5, 0)
	get_viewport().push_input(mm, true)  # headless: no window, so in the viewport's own coordinates
	await _frames(2)
	assert_eq(get_viewport().gui_get_hovered_control(), bs[0], "the pointer is over the button")
	await _wait(0.2)
	assert_null(_feel.tip.showing(), "not at once")
	await _wait(0.4)
	assert_eq(_feel.tip.showing(), bs[0], "the hovered button's tip")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = at
	mb.global_position = at
	get_viewport().push_input(mb, true)
	await _frames(2)
	assert_null(_feel.tip.showing(), "a click hides it")
	var up := mb.duplicate() as InputEventMouseButton
	up.pressed = false
	get_viewport().push_input(up, true)
	await _wait(0.6)
	assert_null(_feel.tip.showing(), "and it stays away until the pointer leaves")
	await _frames(2)


## A page that goes back on Esc / B, as the workbench does.
class Page extends Node:
	var backs: int = 0
	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			backs += 1
			get_viewport().set_input_as_handled()


## Godot's own tooltip popup on `c` (drawn as nothing), null when there is none.
func _engine_tip(c: Control) -> PopupPanel:
	for n: Node in c.get_children():
		if n is PopupPanel:
			return n as PopupPanel
	return null


func test_the_first_esc_goes_back_while_the_mouse_rests_on_a_dim_button() -> void:
	var bs: Array[Button] = _buttons(1)
	bs[0].disabled = true
	bs[0].tooltip_text = "Need 12 more cubes."
	var page := Page.new()
	_layer.add_child(page)
	await _frames(2)
	var at: Vector2 = UIFeel.screen_rect(bs[0]).get_center()
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	var backs: int = 0
	for press: InputEvent in [b, esc]:
		var mm := InputEventMouseMotion.new()
		mm.position = at
		mm.global_position = at
		mm.relative = Vector2(5, 0)
		get_viewport().push_input(mm, true)
		var until: int = Time.get_ticks_msec() + 3000
		while _engine_tip(bs[0]) == null and Time.get_ticks_msec() < until:
			await get_tree().process_frame
		assert_not_null(_engine_tip(bs[0]), "Godot's popup is up under the resting mouse")
		for down: bool in [true, false]:
			var e := press.duplicate() as InputEvent
			e.set("pressed", down)
			get_viewport().push_input(e, true)
			await _frames(2)
		backs += 1
		assert_eq(page.backs, backs, "one press of %s goes back" % press.as_text())
		assert_null(_engine_tip(bs[0]), "and the popup is gone")


func test_list_detail_price_tag_and_dim_button_say_what_and_why() -> void:
	var ready: Dictionary = {"id": "a", "name": "Scoop size", "state": "ready", "action": "Upgrade", "price": {"cubes": 40.0}}
	var tip: PackedStringArray = ListDetail.tag_tip(ready).split("\n")
	assert_eq(tip[0], "Upgrade")
	assert_eq(tip[1], "Scoop size")
	assert_string_contains(tip[2], "40")
	var short: Dictionary = {"id": "b", "name": "Bigger hopper", "state": "short", "action": "Upgrade", "price": {"cubes": 1.0e12}}
	var missing := Currencies.missing("cubes", short.price.cubes)
	assert_gt(missing, 0.0)
	assert_eq(ListDetail.block_reason(short), "You still need %s." % L10nFmt.amount("cubes", missing))
	var locked: Dictionary = {"id": "c", "name": "Magnet", "state": "locked", "requires": "Hub level 2"}
	assert_string_contains(ListDetail.tag_tip(locked), "Hub level 2")
	assert_eq(ListDetail.tag_tip({"id": "d", "state": "done"}), "", "nothing to say on a done row")


func test_refused_price_stays_on_the_live_panel_when_an_unload_changes_the_bill() -> void:
	var old_wallet := GameState.currencies
	var planet := PlanetCfg.current
	PlanetCfg.current = "verdance"
	GameState.currencies = {"cubes": BigNum.from_float(4.0)}
	var price := {"cubes": 35.0}
	var menu := ListDetail.new()
	menu.size = Vector2(750, 420)
	menu.provider = func() -> Array:
		return [{"id": "chest", "name": "Chest Size", "action": "Buy",
			"state": "ready" if GameState.can_afford_all(price) else "short", "price": price}]
	_layer.add_child(menu)
	await _frames(3)
	var stale := ListDetail.short_text(price)
	var notices: Array[String] = []
	var listener := func(line: String, _kind: String) -> void: notices.append(line)
	EventBus.toast.connect(listener)
	menu._do("chest")
	EventBus.toast.disconnect(listener)
	assert_eq(menu._d_req.text, "You still need 31 cubes.")
	assert_true(menu._d_req.is_visible_in_tree())
	assert_true(menu._d_btn.disabled)
	assert_false(notices.has(stale), "the old balance must never reach the field after closing the workbench")
	GameState.currencies.cubes = BigNum.from_float(8.0)
	menu.refresh()
	assert_eq(menu._d_req.text, "You still need 27 cubes.")
	GameState.currencies.cubes = BigNum.from_float(35.0)
	menu.refresh()
	assert_false(menu._d_btn.disabled)
	assert_eq(menu._d_req.text, "You can buy this now.")
	await _frames(2)  # Allow the discarded price chips to leave the tree.
	GameState.currencies = old_wallet
	PlanetCfg.current = planet

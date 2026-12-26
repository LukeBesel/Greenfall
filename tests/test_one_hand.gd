extends GutTest
## Playing with one hand or with the mouse alone (planet/sphere/sphere_input.gd "One hand, or the mouse
## alone"), with real input events through Input -> SphereInput -> Patch -> SphereMotor: the boost as a
## toggle, the full hop from a tap, the mouse's buttons and wheel, what ends each of them, and that
## nothing changes with the defaults. The mouse's events go to mouse_event() by hand: a headless run
## never captures the mouse. The bar tests use the real buttons with a small orbit fixture.

var lumi: Patch
var inp: SphereInput
var _was: Dictionary = {}
var _events: Dictionary = {}
var _overrides: Dictionary
var _cleared: Dictionary
var _pointer: Input.MouseMode


func before_all() -> void:
	for k: String in ["hold_to_boost", "full_hop_on_tap", "mouse_only", "hold_to_scoop"]:
		_was[k] = Settings.get(k)
	lumi = await InputProbe.make_lumi(get_tree())
	inp = lumi.input as SphereInput


func before_each() -> void:
	_pointer = Input.mouse_mode
	Settings.hold_to_boost = true
	Settings.full_hop_on_tap = false
	Settings.mouse_only = false
	Settings.hold_to_scoop = true
	inp.clear_toggles()
	lumi.boost_charge.refill()
	await InputProbe._home(get_tree(), lumi)


func after_each() -> void:
	Input.mouse_mode = _pointer
	if _events.is_empty():
		return
	InputProbe.all_up()
	for action: String in _events:
		var saved: Array = _events[action]
		InputMap.action_erase_events(action)
		for ev: InputEvent in saved[0]:
			InputMap.action_add_event(action, ev)
		InputMap.action_set_deadzone(action, float(saved[1]))
	_events.clear()
	Settings._overrides = _overrides
	Settings._cleared = _cleared


## Use the real swap rules. A binding can move a spare in another set too.
func _bind_for_test(action: String, control: InputEvent) -> void:
	if _events.is_empty():
		_overrides = Settings._overrides.duplicate()
		_cleared = Settings._cleared.duplicate()
		for other: String in Settings._defaults:
			_events[other] = [InputMap.action_get_events(other), InputMap.action_get_deadzone(other)]
	assert_true(bool(Settings.bind(action, control)["ok"]), action)


func after_all() -> void:
	for k: String in _was:
		Settings.set(k, _was[k])
	InputProbe.all_up()
	if is_instance_valid(lumi):
		lumi.free()


func _ticks(seconds: float) -> void:
	await InputProbe.ticks(get_tree(), maxi(2, ceili(seconds * Engine.physics_ticks_per_second)))


func _tap(code: Key) -> void:
	InputProbe.key(code, true)
	await _ticks(0.03)
	InputProbe.key(code, false)
	await _ticks(0.03)


func _mouse(b: MouseButton, down: bool = true) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	return e


## A fresh turn of the wheel, whatever the last test did with it.
func _wheel(b: MouseButton) -> int:
	inp._wheel_ms = -100000
	return inp.mouse_event(_mouse(b))


# --- The defaults ---------------------------------------------------------------------------------

func test_with_the_defaults_the_boost_and_the_hop_are_held() -> void:
	InputProbe.key(KEY_SHIFT, true)
	await _ticks(0.05)
	assert_true(inp.boost_held())
	InputProbe.key(KEY_SHIFT, false)
	await _ticks(0.05)
	assert_false(inp.boost_held(), "let go: over")
	await _tap(KEY_SPACE)
	assert_false(inp.jump_held(), "a tap is a small hop")
	for b: MouseButton in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		assert_eq(inp.mouse_event(_mouse(b)), SphereInput.Took.NO, "the mouse is left alone (%d)" % b)
	assert_false(inp._walk_on)


# --- The boost as a toggle -------------------------------------------------------------------------

func test_boost_toggle_starts_and_stops_with_a_tap() -> void:
	Settings.hold_to_boost = false
	InputProbe.key(KEY_W, true)
	await _ticks(0.3)
	await _tap(KEY_SHIFT)
	assert_true(inp.boost_held(), "on after the button is let go")
	await _ticks(0.5)
	assert_true(inp.boost_held(), "and stays on while he moves")
	await _tap(KEY_SHIFT)
	assert_false(inp.boost_held(), "the second press ends it")


func test_boost_toggle_ends_standing_still_and_on_an_empty_charge() -> void:
	Settings.hold_to_boost = false
	InputProbe.key(KEY_W, true)
	await _ticks(0.3)
	await _tap(KEY_SHIFT)
	InputProbe.key(KEY_W, false)
	await _ticks(InputFeel.num("boost_idle_s") + 0.1)
	assert_false(inp.boost_held(), "standing still")
	InputProbe.key(KEY_W, true)
	await _ticks(0.3)
	await _tap(KEY_SHIFT)
	assert_true(inp.boost_held())
	lumi.boost_charge.charge = 0.0
	lumi.boost_charge.dry = true
	await _ticks(0.03)
	assert_false(inp.boost_held(), "empty")
	lumi.boost_charge.refill()
	await _ticks(0.05)
	assert_false(inp.boost_held(), "and it does not start again by itself")


func test_double_tap_forward_is_the_same_toggle() -> void:
	Settings.hold_to_boost = false
	await _tap(KEY_W)
	InputProbe.key(KEY_W, true)
	await _ticks(0.05)
	assert_true(inp._boost_on)
	await _tap(KEY_SHIFT)
	assert_false(inp.boost_held(), "the boost button ends it with the key still down")


# --- The full hop from a tap ------------------------------------------------------------------------

func test_full_hop_from_a_tap() -> void:
	var small: float = await _hop_height()
	Settings.full_hop_on_tap = true
	var full: float = await _hop_height()
	assert_gt(full, small * 1.2, "a tap hops higher (%.2f m, before %.2f m)" % [full, small])
	await _ticks(InputFeel.num("full_hop_s"))
	assert_false(inp.jump_held(), "not held for good: it would count as trying to move")


func _hop_height() -> float:
	await InputProbe._home(get_tree(), lumi)
	InputProbe.key(KEY_SPACE, true)
	await InputProbe.ticks(get_tree(), 2)
	InputProbe.key(KEY_SPACE, false)
	var top: float = 0.0
	for i: int in ceili(0.5 * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		top = maxf(top, lumi.hop_lift())
	return top


# --- The mouse alone ----------------------------------------------------------------------------------

func test_middle_click_walks_and_stops() -> void:
	Settings.mouse_only = true
	assert_eq(inp.mouse_event(_mouse(MOUSE_BUTTON_MIDDLE)), SphereInput.Took.YES)
	inp.mouse_event(_mouse(MOUSE_BUTTON_MIDDLE, false))
	await _ticks(0.4)
	assert_almost_eq(inp.get_world_move(0.0).z, -1.0, 0.001, "forward, at full speed")
	assert_gt(lumi.sphere_motor.hv.length(), 2.0, "he walks")
	assert_false(Input.is_action_pressed("move_forward"), "no key is faked")
	inp.mouse_event(_mouse(MOUSE_BUTTON_MIDDLE))
	await _ticks(0.1)
	assert_eq(inp.get_world_move(0.0), Vector3.ZERO, "the next click stops him")
	inp.mouse_event(_mouse(MOUSE_BUTTON_MIDDLE))
	await _ticks(0.1)
	await _tap(KEY_S)
	assert_false(inp._walk_on, "and so does the back key")


func test_a_button_the_player_bound_is_left_alone() -> void:
	Settings.mouse_only = true
	var had: Array[InputEvent] = InputMap.action_get_events("jump")
	InputMap.action_add_event("jump", _mouse(MOUSE_BUTTON_MIDDLE))
	assert_eq(inp.mouse_event(_mouse(MOUSE_BUTTON_MIDDLE)), SphereInput.Took.NO)
	assert_false(inp._walk_on)
	InputMap.action_erase_events("jump")
	for e: InputEvent in had:
		InputMap.action_add_event("jump", e)
	assert_true(SphereInput.mouse_free(MOUSE_BUTTON_MIDDLE))


func test_rebound_look_buttons_neither_walk_nor_use() -> void:
	Settings.mouse_only = true
	var pad := Settings.binding("look_up", true)
	for action: String in Settings.LOOK:
		_bind_for_test(action, Settings._mouse(MOUSE_BUTTON_MIDDLE))
		assert_eq(inp.mouse_event(_mouse(MOUSE_BUTTON_MIDDLE)), SphereInput.Took.NO, action)
		assert_false(inp._walk_on)
	_bind_for_test("look_up", Settings._mouse(MOUSE_BUTTON_RIGHT))
	assert_eq(inp.mouse_event(_mouse(MOUSE_BUTTON_RIGHT)), SphereInput.Took.NO)
	assert_true(inp._asked.is_empty())
	assert_true(Settings.same_event(pad, Settings.binding("look_up", true)))
	assert_true(Settings.same_event(Settings._joy(JOY_BUTTON_X), Settings.binding("cube", true)))


func test_a_rebound_left_button_can_steer_while_the_right_bales() -> void:
	Settings.mouse_only = true
	_bind_for_test("move_forward", Settings._mouse(MOUSE_BUTTON_LEFT))
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, true)
	await _ticks(0.05)
	assert_true(Input.is_action_pressed("move_forward"))
	assert_false(inp.scoop_held())
	assert_eq(inp.mouse_event(_mouse(MOUSE_BUTTON_RIGHT)), SphereInput.Took.YES)
	assert_eq(inp._asked, ["cube"] as Array[String])
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, false)


func test_a_left_click_is_a_toggle_however_slow() -> void:
	Settings.mouse_only = true
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, true)
	await _ticks(InputFeel.num("scoop_tap_s") + 0.2)
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, false)
	await _ticks(0.05)
	assert_true(inp.scoop_held(), "a slow click stays on")
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, true)
	await _ticks(0.05)
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, false)
	await _ticks(0.05)
	assert_false(inp.scoop_held(), "the next click is off")


func test_right_click_uses_when_it_can_and_bales_otherwise() -> void:
	Settings.mouse_only = true
	inp.mouse_event(_mouse(MOUSE_BUTTON_RIGHT))
	assert_eq(inp._asked, ["cube"] as Array[String], "nothing to use: a bale")
	inp.clear_toggles()
	lumi.prompt = "E   Open the workbench"
	inp.mouse_event(_mouse(MOUSE_BUTTON_RIGHT))
	assert_eq(inp._asked, ["interact"] as Array[String])
	inp.clear_toggles()
	lumi.prompt = ""


## The right button is bound to the bale as well: its plain press must not bale on top of the use.
func test_the_plain_right_click_does_not_bale_by_itself() -> void:
	Settings.mouse_only = true
	InputProbe.mouse_btn(MOUSE_BUTTON_RIGHT, true)
	var baled: bool = false
	for i: int in 6:
		await get_tree().physics_frame
		baled = baled or inp.cube_pressed()
	InputProbe.mouse_btn(MOUSE_BUTTON_RIGHT, false)
	assert_false(baled)


func test_what_is_asked_counts_for_one_tick() -> void:
	var one := SphereInput.new()
	one.enabled = true
	one._was_enabled = true
	await _ticks(0.05)
	one.ask("cube")
	assert_false(one.cube_pressed(), "not before the next tick")
	one.update(0.016)
	assert_true(one.cube_pressed())
	assert_false(one.jump_pressed())
	one.update(0.016)
	assert_false(one.cube_pressed(), "once")
	one.ask("jump")
	one.enabled = false
	one.update(0.016)
	one.enabled = true
	await _ticks(0.05)
	one.update(0.016)
	assert_false(one.jump_pressed(), "a screen forgets it")


func test_the_wheel_does_one_thing_per_turn() -> void:
	Settings.mouse_only = true
	assert_eq(_wheel(MOUSE_BUTTON_WHEEL_UP), SphereInput.Took.YES)
	assert_eq(inp._asked, ["jump"] as Array[String], "up hops")
	inp.clear_toggles()
	inp.mouse_event(_mouse(MOUSE_BUTTON_WHEEL_UP))
	assert_eq(inp._asked, [] as Array[String], "the same turn hops once")
	assert_eq(_wheel(MOUSE_BUTTON_WHEEL_DOWN), SphereInput.Took.BAR, "down opens the bar")
	assert_eq(inp.mouse_event(_mouse(MOUSE_BUTTON_WHEEL_DOWN)), SphereInput.Took.YES)


func test_two_fingers_on_a_trackpad_are_the_wheel() -> void:
	Settings.mouse_only = true
	inp._wheel_ms = -100000
	var swipe := InputEventPanGesture.new()
	swipe.delta = Vector2(0.0, InputFeel.num("swipe_min") * 0.6)
	assert_eq(inp.mouse_event(swipe), SphereInput.Took.YES, "a touch is not a swipe yet")
	assert_eq(inp.mouse_event(swipe), SphereInput.Took.BAR)


func test_right_click_with_the_left_button_held_opens_the_bar() -> void:
	Settings.mouse_only = true
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, true)
	await _ticks(0.05)
	assert_true(inp.scoop_held())
	assert_eq(inp.mouse_event(_mouse(MOUSE_BUTTON_RIGHT)), SphereInput.Took.BAR)
	assert_false(bool(inp.keep()["scoop"]), "the left click was for the bar, not for the scoop")
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, false)
	await _ticks(0.03)


# --- What ends them -------------------------------------------------------------------------------------

func _all_on() -> void:
	inp._walk_on = true
	inp._set_boost(true)
	inp._scoop_toggled = true
	await _ticks(0.1)
	assert_true(inp._walk_on and inp.boost_held() and inp.scoop_held(), "(all three are on)")


func _assert_off(why: String) -> void:
	assert_false(inp._walk_on, "%s: walking" % why)
	assert_false(inp._boost_on, "%s: boosting" % why)
	assert_false(inp._scoop_toggled, "%s: scooping" % why)


func test_a_screen_and_leaving_the_window_end_everything() -> void:
	Settings.mouse_only = true
	Settings.hold_to_boost = false
	await _all_on()
	inp.enabled = false
	await _ticks(0.03)
	inp.enabled = true
	await _ticks(0.05)
	_assert_off("a screen")
	await _all_on()
	var guard := InputGuard.instance()
	guard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	guard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await _ticks(0.05)
	_assert_off("leaving the window")


func test_the_bar_puts_back_what_went_on() -> void:
	Settings.mouse_only = true
	await _all_on()
	var kept: Dictionary = inp.keep()
	inp.enabled = false
	inp._sync()
	_assert_off("the bar is up")
	inp.enabled = true
	inp._sync()
	inp.resume(kept)
	assert_true(inp._walk_on and inp._boost_on and inp._scoop_toggled)
	inp.clear_toggles()
	InputGuard.focus_epoch += 1
	inp.resume(kept)
	_assert_off("the window was left while the bar was up")


func test_nothing_happens_aboard_the_rocket_or_in_a_film() -> void:
	Settings.mouse_only = true
	lumi.cine_hold = true
	assert_eq(inp.mouse_event(_mouse(MOUSE_BUTTON_MIDDLE)), SphereInput.Took.NO)
	lumi.cine_hold = false
	lumi.process_mode = Node.PROCESS_MODE_DISABLED
	assert_eq(inp.mouse_event(_mouse(MOUSE_BUTTON_MIDDLE)), SphereInput.Took.NO)
	lumi.process_mode = Node.PROCESS_MODE_INHERIT
	assert_false(inp._walk_on)


# --- Juno's keyboard tabs -------------------------------------------------------------------------

class KeyTabs extends JunoHub:
	var starts: Array[String] = []
	var old_inset := JunoHub.inset

	func pages() -> Array[String]:
		var shown: Array[String] = []
		for entry: Array in PAGES:
			shown.append(str(entry[0]))
		return shown

	func _start_mode(id: String) -> void:
		starts.append(id)

	func _exit_tree() -> void:
		super()
		JunoHub.inset = old_inset


func test_keyboard_can_confirm_a_juno_mode_past_the_ninth_tab() -> void:
	_bind_for_test("juno_tab_next", Settings._key(KEY_Y))
	_bind_for_test("ui_accept", Settings._key(KEY_U))
	var hub := KeyTabs.new()
	add_child_autofree(hub)
	hub._set_bar(true)
	hub.page = "map"
	var next := Settings._key(KEY_Y)
	next.pressed = true
	var accept := Settings._key(KEY_U)
	accept.pressed = true
	for i: int in 4:
		hub._input(next)  # from Map through Call vehicle, Scan, Lens to Photo
	assert_eq(hub._pick, "photo")
	assert_eq(hub.page, "map")
	var field := LineEdit.new()
	hub.add_child(field)
	field.grab_focus()
	assert_same(hub.get_viewport().gui_get_focus_owner(), field)
	hub._input(next)
	hub._input(accept)
	assert_eq(hub._pick, "photo", "typing stays in the editor")
	field.release_focus()
	accept.echo = true
	hub._input(accept)
	assert_true(hub.starts.is_empty(), "a held key never confirms")
	accept.echo = false
	hub._input(accept)
	assert_eq(hub.starts, ["photo"] as Array[String])
	assert_false(hub.is_open)
	hub._set_bar(true)
	hub.page = "map"
	hub._input(accept)
	assert_true(hub.is_open)
	assert_eq(hub.starts.size(), 1, "reopening forgot the selection")


# --- The bar's buttons -------------------------------------------------------------------------------

class BarPatch extends Patch:
	var placements := 0

	func place_top_cube() -> void:
		placements += 1


class BarWorld extends Node3D:
	var orbit: SliceOrbit
	var patch: BarPatch
	var bot := true  # keep the pointer free in OrbitCrews.on_view


## Only the buttons need to be in the tree. Step this Patch's input by hand.
func _action_bar() -> MouseBar:
	var w := BarWorld.new()
	autofree(w)
	w.patch = BarPatch.new()
	w.add_child(w.patch)
	var keys := SphereInput.new()
	keys.body = w.patch
	w.patch.input = keys
	keys.update(0.016)
	w.orbit = SliceOrbit.new()
	w.add_child(w.orbit)
	w.orbit.w = w
	w.orbit.cam = SphereCam.new()
	w.add_child(w.orbit.cam)
	w.orbit.crews = OrbitCrews.new()
	w.add_child(w.orbit.crews)
	var bar := MouseBar.new()
	bar.world = w
	add_child_autofree(bar)
	return bar


func test_left_click_bound_to_pause_still_belongs_to_the_open_bar() -> void:
	Settings.mouse_only = true
	_bind_for_test("pause", Settings._mouse(MOUSE_BUTTON_LEFT))
	var bar := _action_bar()
	var keys := bar._keys()
	assert_true(bar.open())
	var click := _mouse(MOUSE_BUTTON_LEFT)
	assert_true(click.is_action_pressed("pause"))
	bar._input(click)
	assert_true(bar.is_open, "the press still has to reach the button")
	assert_false(keys.enabled)
	bar._on_beside(click)
	assert_true(bar.is_open)
	bar._on_beside(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_false(bar.is_open)
	assert_true(keys.enabled)
	assert_false(keys._fresh(), "the release cannot act again on Lumi")


func test_bar_drop_only_while_carrying_places_once_without_use() -> void:
	Settings.mouse_only = true
	var bar := _action_bar()
	var keys := bar._keys()
	var patch := (bar.world as BarWorld).patch
	assert_true(bar.open())
	if not bar._buttons.has("drop"):
		fail_test("The bar needs a dedicated Drop button")
		return
	var drop: Button = bar._buttons["drop"]
	assert_false(drop.visible)
	bar.press("close")
	var bale := JunkCube.new()
	patch.add_child(bale)
	patch.carried.append(bale)
	patch.prompt = "pick_up"
	assert_true(bar.open())
	assert_true(drop.visible)
	drop.pressed.emit()
	assert_false(bar.is_open)
	keys.update(0.016)
	assert_false(keys.drop_pressed(), "the closing click stays in the bar")
	await _ticks(0.05)
	keys.update(0.016)
	assert_true(keys.drop_pressed())
	assert_false(keys.interact_pressed())
	patch._handle_interact()
	keys.update(0.016)
	patch._handle_interact()
	assert_eq(patch.placements, 1)


func test_rebound_scoop_works_from_the_bar_and_a_screen_clears_it() -> void:
	Settings.mouse_only = true
	var bar := _action_bar()
	var keys := bar._keys()
	assert_true(bar.open())
	if not bar._buttons.has("scoop"):
		fail_test("The bar needs the rebound tool action")
		return
	var scoop: Button = bar._buttons["scoop"]
	assert_false(scoop.visible)
	bar.press("close")
	_bind_for_test("move_forward", Settings._mouse(MOUSE_BUTTON_LEFT))
	for on: bool in [true, false, true]:
		assert_true(bar.open())
		assert_true(scoop.visible)
		assert_false(keys.scoop_held(), "off while the bar owns the pointer")
		scoop.pressed.emit()
		assert_eq(keys.scoop_held(), on)
		assert_true(keys._asked.is_empty())
	# A screen taking over even before the next tick discards the kept toggle.
	assert_true(bar.open())
	bar.shut({}, false)
	bar._so().on_modal_closed()
	keys.update(0.016)
	assert_false(keys.scoop_held())


# --- The Close button -------------------------------------------------------------------------------------

func test_the_close_button_is_only_there_for_the_mouse_alone() -> void:
	var host := CanvasLayer.new()
	add_child_autofree(host)
	var hits: Array[int] = [0]
	var c := MouseClose.add(host, "Close", func() -> void: hits[0] += 1)
	c._process(0.0)
	assert_false(c.visible)
	Settings.mouse_only = true
	c._process(0.0)
	assert_true(c.visible)
	(c.get_child(0) as Button).pressed.emit()
	assert_eq(hits[0], 1)
	c._input(_mouse(MOUSE_BUTTON_RIGHT))
	assert_eq(hits[0], 2, "a right click too")
	host.visible = false
	c._process(0.0)
	assert_false(c.visible, "it goes with what it closes")

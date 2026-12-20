extends GutTest
## O117 (Opus queue, release resilience): focus loss and input-device switching in the middle of a
## paid confirmation. Real production UI (ListDetail with the real workbench provider
## BenchLists.research and real Research), real engine input routing (Viewport.push_input of key,
## joypad, action and mouse events), real window focus notifications, and the real Nursery
## retire refund. Independent ledger: Research currency before/after, acted-signal count,
## Research state, Parts and the Nursery record list. Report: docs/opus/O117.md.

var _keep: Array
var _acts: int = 0


func before_each() -> void:
	_keep = [GameState.currencies.duplicate(), GameState.flags.duplicate(true), GameState.stats.duplicate(true),
		GameState.upgrades.duplicate(), GameState._income_log, GameState.world, GameState.orbit.duplicate(true),
		Settings.last_input_pad]
	GameState._income_log = []
	GameState.flags = {}
	GameState.currencies = {}
	GameState.upgrades = {}
	GameState.world = {}
	Research.now_override = 1000.0
	_acts = 0


func after_each() -> void:
	GameState.currencies = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.upgrades = _keep[3]
	GameState._income_log = _keep[4]
	GameState.world = _keep[5]
	GameState.orbit = _keep[6]
	Settings.last_input_pad = _keep[7]
	Research.now_override = -1.0
	await get_tree().process_frame


func _money() -> float:
	return GameState.get_currency(Research.CURRENCY).to_float()


func _panel() -> ListDetail:
	GameState.add_currency(Research.CURRENCY, BigNum.from_float(100.0 * Research.note_cubes()))
	var panel := ListDetail.new()
	panel.categories = BenchLists.research_cats()
	panel.provider = BenchLists.research
	add_child_autofree(panel)
	panel.acted.connect(func(_id: String) -> void: _acts += 1)
	return panel


## A startable project that costs something (first research row that is "ready").
func _ready_id(panel: ListDetail) -> String:
	for it: Dictionary in panel._cat_items():
		if str(it.get("state", "")) == "ready" and not it.has("refund_tip"):
			return str(it["id"])
	return ""


func _push(ev: InputEvent) -> void:
	get_viewport().push_input(ev, true)  # headless: the viewport's own coordinates


func _key_accept(down: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ENTER
	e.physical_keycode = KEY_ENTER
	e.pressed = down
	return e


func _pad_accept(down: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_A
	e.pressed = down
	e.pressure = 1.0 if down else 0.0
	return e


func _mouse(at: Vector2, down: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	return e


func _focus_out_and_back() -> void:
	# What the OS window sends when another window takes focus, and when it comes back.
	get_tree().root.notification(Window.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait_process_frames(2)
	get_tree().root.notification(Window.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await wait_process_frames(1)


func _switch_device(pad: bool) -> void:
	Settings.last_input_pad = pad
	Settings.input_device_changed.emit(pad)


# --- 1. Keyboard confirm, switch to a pad, confirm again at once ------------------------------

func test_keyboard_then_pad_confirm_executes_once() -> void:
	var panel := _panel()
	await wait_process_frames(3)
	var id := _ready_id(panel)
	assert_ne(id, "", "a startable paid project exists")
	assert_true(panel.select_id(id))
	var row: Button = panel._rows[id]
	row.grab_focus()
	await wait_process_frames(1)
	var before := _money()
	_push(_key_accept(true))
	_push(_key_accept(false))
	_switch_device(true)  # the pad wakes up: glyphs redraw, panels may rebuild
	_push(_pad_accept(true))
	_push(_pad_accept(false))
	await wait_process_frames(2)
	var spent := before - _money()
	gut.p("kbd+pad inside %d ms: acts=%d spent=%.1f active=%s" % [ListDetail.REACT_MS, _acts, spent, Research.active_id()])
	assert_eq(_acts, 1, "one paid action from two confirms within REACT_MS")
	assert_almost_eq(spent, Research.cost(id).to_float(), 0.001, "charged exactly once")
	assert_eq(Research.active_id(), id, "the second confirm did not turn into Cancel (refund)")
	# Positive control: the pad route is live. After REACT_MS the same row's action is
	# "Cancel (refund)" by design (a deliberate second press), and the ledger returns to zero.
	await wait_seconds(float(ListDetail.REACT_MS) / 1000.0 + 0.1)
	_push(_pad_accept(true))
	_push(_pad_accept(false))
	await wait_process_frames(2)
	gut.p("pad again after %d ms: acts=%d net=%.1f active=%s" % [ListDetail.REACT_MS, _acts, before - _money(), Research.active_id()])
	assert_eq(_acts, 2, "the pad confirm reaches the row")
	assert_almost_eq(before - _money(), 0.0, 0.001, "cancel refunds exactly the one charge")


# --- 2. Confirm, lose focus, come back, confirm again --------------------------------------------

func test_focus_loss_between_confirms_does_not_repeat_a_purchase() -> void:
	var panel := _panel()
	await wait_process_frames(3)
	var id := _ready_id(panel)
	assert_true(panel.select_id(id))
	var row: Button = panel._rows[id]
	row.grab_focus()
	await wait_process_frames(1)
	var before := _money()
	_push(_pad_accept(true))
	await _focus_out_and_back()   # release lost in another window
	_push(_pad_accept(false))     # a stale release must not buy again
	_push(_key_accept(true))
	_push(_key_accept(false))     # keyboard confirm right after focus returns (< REACT_MS)
	await wait_process_frames(2)
	gut.p("pad press, focus out/in, pad release, key: acts=%d spent=%.1f" % [_acts, before - _money()])
	assert_lte(_acts, 1, "never two paid actions")
	assert_almost_eq(before - _money(), Research.cost(id).to_float() * _acts, 0.001, "ledger matches the actions")


# --- 3. Mouse held on the price tag while the window loses focus ------------------------------

func test_price_tag_press_interrupted_by_focus_loss_never_buys() -> void:
	var panel := _panel()
	await wait_process_frames(3)
	var id := _ready_id(panel)
	assert_true(panel.select_id(id))
	await wait_process_frames(2)
	var tag: Control = (panel._rows[id] as Button).get_meta("parts")[3]
	var at := tag.get_global_rect().get_center()
	var before := _money()
	_push(_mouse(at, true))
	await wait_process_frames(1)
	assert_true(bool(tag.get_meta("armed", false)), "press on the tag arms it")
	await _focus_out_and_back()
	gut.p("after focus out: tag armed=%s acts=%d" % [tag.get_meta("armed", false), _acts])
	_push(_mouse(at, false))  # the button comes up over the tag after the window is back
	await wait_process_frames(2)
	var tag_acts := _acts
	gut.p("price tag: acts=%d spent=%.1f" % [tag_acts, before - _money()])
	# Baseline: the detail pane's Buy button (a Button) drops the press on focus loss.
	Research.cancel(id)
	_acts = 0
	assert_true(panel.select_id(id))
	await wait_process_frames(2)
	var btn_at := panel._d_btn.get_global_rect().get_center()
	_push(_mouse(btn_at, true))
	await wait_process_frames(1)
	await _focus_out_and_back()
	_push(_mouse(btn_at, false))
	await wait_process_frames(2)
	gut.p("Buy button baseline: acts=%d" % _acts)
	assert_eq(_acts, 0, "a Button drops a press interrupted by focus loss (engine baseline)")
	assert_eq(tag_acts, 0, "the release after focus loss reaches no control (engine drops mouse focus), so no purchase")
	# The tag keeps a stale 'armed' meta, but only a release can buy and the engine routes a
	# release only to the control that took the press; the next press re-arms from scratch.
	# Control: an uninterrupted click on the tag buys once.
	Research.cancel(id)
	_acts = 0
	assert_true(panel.select_id(id))
	await wait_seconds(float(ListDetail.REACT_MS) / 1000.0 + 0.1)
	_push(_mouse(at, true))
	_push(_mouse(at, false))
	await wait_process_frames(2)
	assert_eq(_acts, 1, "positive control: a whole click on the tag buys once")


# --- 4. Retire refund cannot run twice for one robot --------------------------------------------

func test_defect_nursery_retire_twice_in_one_frame_refunds_twice() -> void:
	YardBuilds.mark_built("nursery")
	assert_true(YardBuilds.built("nursery"))
	var r := Robot.new()
	r.type_id = "scoopie"
	r.tier = 0
	r.robot_name = "Pip-01"
	add_child_autofree(r)
	var parts0 := GameState.get_currency("parts").to_float()
	var a := Nursery.retire(null, r)
	var b := Nursery.retire(null, r)   # same frame: r is queued for deletion but still valid
	var got := GameState.get_currency("parts").to_float() - parts0
	gut.p("retire x2 same frame: first=%s second=%s parts +%.0f records=%d" % [not a.is_empty(), not b.is_empty(), got, Nursery.list().size()])
	assert_false(a.is_empty())
	assert_true(r.is_queued_for_deletion())
	# Base behaviour (REPRODUCES): a second call on the same, already retired robot refunds again.
	assert_false(b.is_empty(), "REPRODUCES on base: second retire accepted")
	assert_almost_eq(got, 2.0 * Nursery.refund_for(0), 0.001, "REPRODUCES: refunded twice")
	assert_eq(Nursery.list().size(), 2, "REPRODUCES: two caretaker records for one robot")
	for e: Variant in get_errors():
		e.handled = true  # the second call also reads global_position of a node already out of the tree
	await get_tree().process_frame


# --- 5. Mouse on the price tag and pad A on the row in the same frame ---------------------------

func test_mouse_tag_and_pad_row_same_frame_execute_once() -> void:
	var panel := _panel()
	await wait_process_frames(3)
	var id := _ready_id(panel)
	assert_true(panel.select_id(id))
	var row: Button = panel._rows[id]
	row.grab_focus()
	await wait_process_frames(2)
	var tag: Control = row.get_meta("parts")[3]
	var at := tag.get_global_rect().get_center()
	var before := _money()
	_push(_mouse(at, true))
	_push(_pad_accept(true))
	_push(_mouse(at, false))
	_push(_pad_accept(false))
	await wait_process_frames(2)
	gut.p("tag click + pad A same frame: acts=%d spent=%.1f" % [_acts, before - _money()])
	assert_eq(_acts, 1)
	assert_almost_eq(before - _money(), Research.cost(id).to_float(), 0.001)

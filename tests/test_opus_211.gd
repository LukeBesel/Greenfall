extends GutTest
## O211: release (and late confirm) events after a purchase screen is replaced or closed.
## Real UpgradesScreen (the workbench; every Bot Bay uses the same class with solo = "bots"),
## real Economy.buy_upgrade, real engine input (Input.parse_input_event). Independent ledger:
## EventBus.upgrade_bought events, the cubes wallet and the "upgrades_bought" stat.
## Devices: Enter (ui_accept), Space (ui_accept + jump), pad A (ui_accept + interact + jump).

const Candidate := preload("res://systems/opus/o211/upgrades_screen_candidate.gd")
const DEVICES: Array[String] = ["enter", "space", "pad_a"]

var _bought: Array = []


func _on_bought(id: String, lv: int) -> void:
	_bought.append([id, lv])


func before_each() -> void:
	_bought.clear()
	if not EventBus.upgrade_bought.is_connected(_on_bought):
		EventBus.upgrade_bought.connect(_on_bought)
	GameState.add_currency("cubes", BigNum.from_float(1.0e9))


func after_each() -> void:
	if EventBus.upgrade_bought.is_connected(_on_bought):
		EventBus.upgrade_bought.disconnect(_on_bought)


# --- ledger --------------------------------------------------------------------------------------

func _snap() -> Dictionary:
	return {"cubes": GameState.get_currency("cubes").to_float(), "stat": float(GameState.stats.get("upgrades_bought", 0.0)),
		"events": _bought.size()}


## Purchases between two snapshots, from the three independent sources (they must agree).
func _delta(a: Dictionary, b: Dictionary) -> Dictionary:
	return {"events": b.events - a.events, "stat": b.stat - a.stat, "spent": a.cubes - b.cubes}


func _assert_ledger(d: Dictionary, want: int, msg: String) -> void:
	assert_eq(d.events, want, msg + " (upgrade_bought events)")
	assert_eq(int(d.stat), want, msg + " (upgrades_bought stat)")
	if want == 0:
		assert_eq(d.spent, 0.0, msg + " (cubes spent)")
	else:
		assert_gt(d.spent, 0.0, msg + " (cubes spent)")


# --- input ---------------------------------------------------------------------------------------

func _ev(dev: String, down: bool) -> InputEvent:
	match dev:
		"enter", "space":
			var k := InputEventKey.new()
			k.keycode = KEY_ENTER if dev == "enter" else KEY_SPACE
			k.physical_keycode = k.keycode
			k.pressed = down
			return k
		"pad_a", "pad_b", "pad_rb":
			var j := InputEventJoypadButton.new()
			j.button_index = {"pad_a": JOY_BUTTON_A, "pad_b": JOY_BUTTON_B, "pad_rb": JOY_BUTTON_RIGHT_SHOULDER}[dev]
			j.pressed = down
			return j
		"esc":
			var e := InputEventKey.new()
			e.keycode = KEY_ESCAPE
			e.physical_keycode = KEY_ESCAPE
			e.pressed = down
			return e
	return null


func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await get_tree().process_frame


func _tap(dev: String) -> void:
	await _send(_ev(dev, true))
	await _send(_ev(dev, false))


## The device that closes the screen with the same hand (pad B for the pad, Esc for keys).
func _closer(dev: String) -> String:
	return "pad_b" if dev.begins_with("pad") else "esc"


func _open(candidate: bool) -> UpgradesScreen:
	var scr: UpgradesScreen = Candidate.new() if candidate else UpgradesScreen.new()
	add_child_autofree(scr)
	await get_tree().process_frame
	scr.open_screen()
	# Past ListDetail's 450 ms same-row repeat guard, so an earlier act cannot mask a later one.
	await get_tree().create_timer(0.6).timeout
	return scr


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func _done(scr: UpgradesScreen) -> void:
	scr.close_screen()
	await get_tree().create_timer(0.2).timeout
	scr.queue_free()
	await get_tree().process_frame


# --- cases ---------------------------------------------------------------------------------------

## Control: the harness buys. One confirm tap on the focused row buys exactly one level.
func test_control_one_tap_buys_once() -> void:
	for cand: bool in [false, true]:
		for dev: String in DEVICES:
			var scr := await _open(cand)
			assert_true(_focus() is Button and scr._root.is_ancestor_of(_focus()), "a row has the focus")
			var a := _snap()
			await _tap(dev)
			_assert_ledger(_delta(a, _snap()), 1, "%s %s: one tap" % ["candidate" if cand else "base", dev])
			await _done(scr)


## The press that opened (or came just before) the screen is released after the focus lands on a
## buyable row: the lone release must not buy.
func test_release_after_open_does_not_buy() -> void:
	for cand: bool in [false, true]:
		for dev: String in DEVICES:
			var a := _snap()
			await _send(_ev(dev, true))
			var scr: UpgradesScreen = Candidate.new() if cand else UpgradesScreen.new()
			add_child_autofree(scr)
			await get_tree().process_frame
			scr.open_screen()
			for i: int in 3:
				await get_tree().process_frame
			assert_true(_focus() is Button and scr._root.is_ancestor_of(_focus()), "focus on a row before the release")
			await _send(_ev(dev, false))
			await get_tree().create_timer(0.1).timeout
			_assert_ledger(_delta(a, _snap()), 0, "%s %s: release after open" % ["candidate" if cand else "base", dev])
			await _done(scr)


## Modal replacement inside the screen: confirm is down on a row of one tab, RB switches the tab
## (the page is rebuilt and the focus moves to the new tab's row), then confirm is released.
func test_release_after_tab_replacement_does_not_buy() -> void:
	for dev: String in DEVICES:
		var scr := await _open(false)
		var before: Control = _focus()
		var tab0: String = scr._tab
		var a := _snap()
		await _send(_ev(dev, true))
		await _tap("pad_rb")
		for i: int in 3:
			await get_tree().process_frame
		assert_ne(scr._tab, tab0, "%s: RB switched the tab" % dev)
		assert_true(_focus() != before and _focus() != null, "%s: the focus moved to the new page" % dev)
		await _send(_ev(dev, false))
		await get_tree().create_timer(0.1).timeout
		_assert_ledger(_delta(a, _snap()), 0, "%s: release after the tab was replaced" % dev)
		await _done(scr)


## Modal replacement: confirm is down on a row, the screen is closed (B / Esc) and another purchase
## screen opens with its own focused row (a Bot Bay replaced by the workbench), then the release.
func test_release_after_screen_replacement_does_not_buy() -> void:
	for dev: String in DEVICES:
		var first := await _open(false)
		var a := _snap()
		await _send(_ev(dev, true))
		await _tap(_closer(dev))
		assert_false(first.is_open, "%s: the first screen closed" % dev)
		var second: UpgradesScreen = UpgradesScreen.new()
		add_child_autofree(second)
		await get_tree().process_frame
		second.open_screen()
		for i: int in 3:
			await get_tree().process_frame
		assert_true(second._root.is_ancestor_of(_focus()), "%s: the second screen has the focus" % dev)
		await _send(_ev(dev, false))
		await get_tree().create_timer(0.1).timeout
		_assert_ledger(_delta(a, _snap()), 0, "%s: release on the replacing screen" % dev)
		await _done(first)
		await _done(second)


## DEFECT (base): a confirm tapped while the closed screen folds away (0.1 s) still buys the row
## that had the focus. Recorded per device on base (the leak) and asserted closed on the candidate.
func test_confirm_during_close_fold() -> void:
	var leaks: Dictionary = {}
	for cand: bool in [false, true]:
		for dev: String in DEVICES:
			var scr := await _open(cand)
			var row: Control = _focus()
			var a := _snap()
			await _tap(_closer(dev))
			assert_false(scr.is_open, "%s: closed by %s" % [dev, _closer(dev)])
			var shown: bool = scr._root.visible
			var kept: bool = _focus() == row
			await _tap(dev)
			await get_tree().create_timer(0.2).timeout
			var d := _delta(a, _snap())
			gut.p("[o211] %s %s: glass shown at tap=%s focus kept=%s bought=%d spent=%.0f" % ["candidate" if cand else "base", dev, shown, kept, d.events, d.spent])
			if cand:
				assert_false(kept, "%s: candidate lets go of the focus on close" % dev)
				_assert_ledger(d, 0, "candidate %s: confirm during the fold" % dev)
			else:
				leaks[dev] = d.events
				assert_true(shown and kept, "%s: base keeps the glass and the focus during the fold" % dev)
				assert_eq(d.events, int(d.stat), "%s: ledger sources agree" % dev)
			await _done(scr)
	gut.p("[o211] base leaks per device: %s" % leaks)
	assert_eq(leaks, {"enter": 1, "space": 1, "pad_a": 1}, "base: one purchase leaks per device (reproduction)")


## After the fold has ended the same tap buys nothing on base either (the window is the fold).
func test_confirm_after_fold_does_not_buy() -> void:
	for dev: String in DEVICES:
		var scr := await _open(false)
		var a := _snap()
		await _tap(_closer(dev))
		await get_tree().create_timer(0.25).timeout
		assert_false(scr._root.visible)
		await _tap(dev)
		await get_tree().create_timer(0.1).timeout
		_assert_ledger(_delta(a, _snap()), 0, "%s: tap after the fold" % dev)
		await _done(scr)


## The candidate reopens normally: focus comes back and one tap buys once (also reopened mid-fold).
func test_candidate_reopen_restores_input() -> void:
	for mid_fold: bool in [false, true]:
		var scr := await _open(true)
		await _tap("pad_b")
		if not mid_fold:
			await get_tree().create_timer(0.25).timeout
		scr.open_screen()
		await get_tree().create_timer(0.6).timeout
		assert_true(_focus() != null and scr._root.is_ancestor_of(_focus()), "reopened (mid fold %s): a row has the focus" % mid_fold)
		var a := _snap()
		await _tap("pad_a")
		_assert_ledger(_delta(a, _snap()), 1, "reopened (mid fold %s): one tap buys once" % mid_fold)
		await _done(scr)


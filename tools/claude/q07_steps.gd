extends RefCounted
## [claude Q07] The steps of tools/claude/q07_probe.gd (a -s script cannot name autoloads).

var t: SceneTree
var w: Node
var scr: UpgradesScreen
var fails: int = 0
var keys_seen: int = 0


func _find_so() -> SliceOrbit:
	var stack: Array[Node] = [t.root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is SliceOrbit:
			return n
		stack.append_array(n.get_children())
	return null


func check(ok: bool, what: String) -> void:
	print("[q07] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for k: int in n:
		await t.process_frame


## A pad button press and release (as a controller sends it), then a few frames.
func pad(b: JoyButton, hold: int = 3) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = true
	e.device = 0
	Input.parse_input_event(e)
	await frames(hold)
	var r := InputEventJoypadButton.new()
	r.button_index = b
	r.pressed = false
	r.device = 0
	Input.parse_input_event(r)
	await frames(4)


func focus() -> Control:
	return t.root.gui_get_focus_owner()


func fname(c: Control) -> String:
	if c == null:
		return "nothing"
	var txt: String = str(c.get("text")) if c.get("text") != null else ""
	return "%s:%s%s" % [c.name, c.get_class(), (" '" + txt.substr(0, 24) + "'") if txt != "" else ""]


## Focus is on a live, visible control inside the bench.
func inside() -> bool:
	var c: Control = focus()
	return c != null and is_instance_valid(c) and not c.is_queued_for_deletion() and c.is_visible_in_tree() and scr.is_ancestor_of(c)


func _tab() -> String:
	return str(scr.get("_tab"))


func _visible_tabs() -> Array[String]:
	var out: Array[String] = []
	for d: Dictionary in UpgradesScreen.TABS:
		var id: String = str(d["id"])
		if id == _tab() or UpgradesScreen.tab_visible(id, w):
			if not (id in UpgradesScreen.SOLO_TABS):
				out.append(id)
	return out


var so: SliceOrbit


func _cmd_open() -> bool:
	return so != null and so.cam != null and str(so.cam.view) == "command"


## D-pad roam: every press keeps the focus inside the bench; returns the distinct controls reached.
func roam(label: String) -> int:
	var seen: Dictionary = {}
	var ok := true
	var where := ""
	for b: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN,
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_LEFT,
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP]:
		await pad(b)
		if not inside():
			ok = false
			where = "after %s the focus is on %s" % [str(b), fname(focus())]
			break
		seen[focus().get_instance_id()] = true
	check(ok, "%s: the D-pad keeps the focus inside the bench%s" % [label, (" (" + where + ")") if where != "" else ""])
	check(scr.is_open, "%s: the D-pad did not close the bench" % label)
	check(not _cmd_open(), "%s: D-pad down did not open the Command view behind the bench" % label)
	return seen.size()


func run(tree: SceneTree) -> void:
	t = tree
	so = null
	for k: int in 600:
		so = _find_so()
		if so != null and so.w != null and not bool(so.w.get("building")):
			break
		await t.create_timer(0.5).timeout
	if so == null or so.w == null:
		print("[q07] FAIL the world never came up")
		t.quit(1)
		return
	w = so.w
	await t.create_timer(4.0).timeout
	scr = w.get("upgrades") as UpgradesScreen
	if scr == null:
		print("[q07] FAIL no workbench screen")
		t.quit(1)
		return
	t.root.window_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventKey or ev is InputEventMouseButton:
			keys_seen += 1)
	GameState.add_currency("cubes", BigNum.from_float(5000.0))
	GameState.add_currency("parts", BigNum.from_float(500.0))
	# Open the way A at the bench does (the walk to the bench and A there are tools/walk_pad.gd's).
	await pad(JOY_BUTTON_LEFT_SHOULDER)  # the first press on a pad: prompts follow it
	scr.open_screen()
	await frames(30)
	var tabs: Array[String] = _visible_tabs()
	print("[q07] bench open on tab %s; tabs a player sees: %s" % [_tab(), str(tabs)])
	check(inside(), "open: the focus is inside the bench (%s)" % fname(focus()))
	# 1. Every tab with RB, then back with LB.
	var start: String = _tab()
	var order: Array[String] = []
	for k: int in tabs.size():
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
		await frames(6)
		order.append(_tab())
		check(inside(), "RB to tab %s: the focus is inside it (%s)" % [_tab(), fname(focus())])
		var fc: Control = focus()
		check(fc == null or not (fc is BaseButton and (fc as BaseButton).disabled) or fc == scr.get("_close_btn"), "tab %s: the focus is not parked on a disabled row (%s)" % [_tab(), fname(fc)])
		var n: int = await roam("tab %s" % _tab())
		print("[q07] tab %s: the D-pad reached %d controls" % [_tab(), n])
	check(_tab() == start, "RB round all %d tabs comes back to the first (%s, order %s)" % [tabs.size(), _tab(), str(order)])
	if tabs.size() > 1:
		await pad(JOY_BUTTON_LEFT_SHOULDER)
		await frames(6)
		check(_tab() == order[order.size() - 2] if order.size() >= 2 else true, "LB goes back one tab (%s)" % _tab())
		check(inside(), "LB: the focus is inside the bench (%s)" % fname(focus()))
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
		await frames(6)
	# 2. Buy with A until nothing is affordable on the first tab; the focus must survive each buy.
	var bought := 0
	for k: int in 6:
		var before: Control = focus()
		if before == null or not (before is BaseButton) or (before as BaseButton).disabled:
			await pad(JOY_BUTTON_DPAD_DOWN)
			continue
		var c0: float = GameState.get_currency("cubes").to_float()
		await pad(JOY_BUTTON_A)
		await frames(20)
		if GameState.get_currency("cubes").to_float() < c0:
			bought += 1
		check(inside(), "buy %d with A (%s): the focus is still inside the bench (%s)" % [k + 1, fname(before), fname(focus())])
	print("[q07] bought %d upgrades with A" % bought)
	# 3. Focus lost on purpose (a mouse click on empty glass would do it): does a D-pad press bring it back?
	var f0: Control = focus()
	if f0:
		f0.release_focus()
	await frames(2)
	check(focus() == null, "focus released (as after a click on empty glass)")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await frames(4)
	check(inside(), "recovery: one D-pad press puts the focus back in the bench (%s)" % fname(focus()))
	if not inside():
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
		await frames(6)
		check(inside(), "recovery: a tab switch (RB) puts the focus back (%s)" % fname(focus()))
	# 4. Cancel with B.
	var carried0: int = ((w.get("patch") as Object).get("carried") as Array).size() if w.get("patch") else -1
	await pad(JOY_BUTTON_B)
	await frames(30)
	check(not scr.is_open, "B closes the bench")
	check(focus() == null or not scr.is_ancestor_of(focus()), "after B no hidden bench control keeps the focus (%s)" % fname(focus()))
	var pm: Variant = w.get("pause_menu")
	check(not (pm is Object and bool((pm as Object).get("is_open"))), "the B that closed the bench did not open the pause menu")
	if carried0 >= 0:
		check(((w.get("patch") as Object).get("carried") as Array).size() == carried0, "the B that closed the bench did not drop what Lumi carries")
	# 5. Reopen: the focus comes back.
	scr.open_screen()
	await frames(30)
	check(inside(), "reopened: the focus is inside the bench again (%s)" % fname(focus()))
	# 6. Y (the bench's own button) closes it too.
	await pad(JOY_BUTTON_Y)
	await frames(30)
	check(not scr.is_open, "Y closes the bench")
	check(keys_seen == 0, "no key or mouse event was sent (%d)" % keys_seen)
	print("[q07] %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	t.quit(0 if fails == 0 else 1)

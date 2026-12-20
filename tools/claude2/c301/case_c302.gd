extends RefCounted
## [C302] Lose the window focus while choosing a build on the workbench, then resume on a
## different device. Earned first load (production checklist on the pad), then three legs:
##  A. pad chooses (Build tab if open, a non-first row), window focus out 1.5 s / in, the
##     KEYBOARD resumes: arrows move from the chosen row, Enter acts on the chosen row, Esc closes.
##  B. keyboard opens and chooses, focus out / in, the PAD resumes: D-pad moves from the row, B closes.
##  C. pad chooses, focus out / in, the MOUSE moves (no click; prompts flip to keyboard), the PAD
##     A then acts on the chosen row, not on another one.
## "Acts on" is read from ListDetail._did_id (set by every _do, bought or refused) and the ledger.


static func _open_tab(h: Node, want: String) -> String:
	var scr: UpgradesScreen = h.call("bench")
	for i: int in 6:
		if str(scr.get("_tab")) == want:
			break
		await h.call("action_button", "ui_tab_next", "next tab")
		await h.call("secs", 0.3)
	return str(scr.get("_tab"))


static func _rows_order(h: Node) -> Array:
	var l: ListDetail = h.call("ld")
	var out: Array = []
	if l == null:
		return out
	for c: Node in (l.get("_list") as Node).get_children():
		for id: String in l.get("_rows"):
			if l.get("_rows")[id] == c:
				out.append(id)
	return out


## Opens the bench at Lumi with `dev` ("pad" or "key"), goes to the Build tab when it is open,
## and D-pads / arrows down `n` rows. Returns the chosen row id.
static func _choose(h: Node, dev: String, n: int) -> String:
	var w: Node = h.get("_w")
	var scr: UpgradesScreen = h.call("bench")
	if dev == "pad":
		await h.call("action_button", "interact", "open the workbench")
	else:
		await h.call("key", _key_of("interact"), "open the workbench")
	await h.call("secs", 0.8)
	h.call("check", scr.is_open, "C302 %s: the bench opens" % dev)
	var vis: bool = UpgradesScreen.tab_visible("build", w)
	if dev == "pad" and vis:
		var t: String = await _open_tab(h, "build")
		h.call("note", "tab now %s" % t)
	h.call("note", "tab %s, rows %s" % [str(scr.get("_tab")), str(_rows_order(h))])
	for i: int in n:
		if dev == "pad":
			await h.call("button", JOY_BUTTON_DPAD_DOWN, "choose")
		else:
			await h.call("key", KEY_DOWN, "choose")
	return h.call("focus_row")


static func _key_of(action: String) -> Key:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k: InputEventKey = ev
			return k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
	return KEY_NONE


static func _ledger(h: Node) -> Dictionary:
	var l: ListDetail = h.call("ld")
	return {"did": str(l.get("_did_id")) if l else "", "ms": int(l.get("_did_ms")) if l else 0,
		"cubes": float(h.call("cubes")), "parts": GameState.get_currency("parts").to_float()}


static func _same_wallet(a: Dictionary, b: Dictionary) -> bool:
	return is_equal_approx(float(a["cubes"]), float(b["cubes"])) and is_equal_approx(float(a["parts"]), float(b["parts"]))


static func _close_and_walk(h: Node, how: String) -> void:
	var scr: UpgradesScreen = h.call("bench")
	if how == "key":
		await h.call("key", KEY_ESCAPE, "close")
	else:
		await h.call("button", JOY_BUTTON_B, "close")
	await h.call("secs", 0.6)
	h.call("check", not scr.is_open and str(h.call("screens")) == "play", "C302: %s closes the bench to play (%s)" % [how, h.call("screens")])


static func run(h: Node) -> void:
	h.set("allow_kbm", true)
	var w: Node = h.get("_w")
	await WalkOpening._checklist()  # earned: bench repaired, one load emptied
	h.call("note", "checklist done: cubes %.1f parts %.1f" % [h.call("cubes"), GameState.get_currency("parts").to_float()])
	await WalkOpening._walk_to(func() -> Vector3: return w.call("bench_pos"), func() -> bool: return bool(w.call("near_bench")), "the bench")
	await h.call("frames", 4)
	var l: ListDetail

	# --- A: pad chooses, focus away, keyboard resumes ---------------------------------------
	var x: String = await _choose(h, "pad", 1)
	l = h.call("ld")
	var order: Array = _rows_order(h)
	h.call("check", x != "" and order.find(x) == 1, "C302 A: the pad chose the second row (%s of %s)" % [x, str(order)])
	var before: Dictionary = _ledger(h)
	await h.call("focus_out_in", 1.5, "(alt-tab while choosing)")
	await h.call("secs", 0.6)  # two list refreshes (every 0.25 s)
	h.call("trace", "A: back, before any input")
	h.call("check", (h.call("bench") as UpgradesScreen).is_open, "C302 A: the bench is still open after the focus round trip")
	h.call("check", str(l.get("_sel")) == x and h.call("focus_row") == x, "C302 A: selection and focus survive the focus loss (sel %s focus %s, chose %s)" % [str(l.get("_sel")), h.call("focus_row"), x])
	h.call("check", _same_wallet(before, _ledger(h)) and str(l.get("_did_id")) == str(before["did"]), "C302 A: nothing acted or spent across the focus loss")
	# The first arrow goes away from the chosen row (Up when it is the last row), the second back.
	var last: bool = order.find(x) == order.size() - 1
	await h.call("key", KEY_UP if last else KEY_DOWN, "keyboard resumes")
	h.call("check", not Settings.last_input_pad, "C302 A: the prompts switch to the keyboard on its first key")
	var x1: String = h.call("focus_row")
	var want: int = order.find(x) + (-1 if last else 1)
	h.call("check", order.find(x1) == want, "C302 A: the first arrow moves on from the chosen row, not from the top (%s -> %s)" % [x, x1])
	await h.call("key", KEY_DOWN if last else KEY_UP, "back to the chosen row")
	h.call("check", h.call("focus_row") == x, "C302 A: the second arrow returns to the chosen row (%s)" % h.call("focus_row"))
	var b1: Dictionary = _ledger(h)
	await h.call("key", KEY_ENTER, "Enter on the chosen row")
	var a1: Dictionary = _ledger(h)
	h.call("note", "A: Enter acted on '%s' (chosen '%s'); cubes %.1f -> %.1f, parts %.1f -> %.1f" % [a1["did"], x, b1["cubes"], a1["cubes"], b1["parts"], a1["parts"]])
	h.call("check", str(a1["did"]) == x and int(a1["ms"]) != int(b1["ms"]), "C302 A: Enter acts on the chosen row (%s)" % a1["did"])
	await _close_and_walk(h, "key")
	h.call("check", (w.get("pause_menu") == null) or not bool((w.get("pause_menu") as Node).get("is_open")), "C302 A: Esc that closed the bench did not also open the pause menu")
	h.call("check", WalkOpening._input_on(), "C302 A: Lumi has the input after the keyboard closed the bench")

	# --- B: keyboard chooses, focus away, pad resumes ----------------------------------------
	await h.call("frames", 6)
	var y: String = await _choose(h, "key", 2)
	l = h.call("ld")
	order = _rows_order(h)
	h.call("note", "B: keyboard chose %s (rows %s)" % [y, str(order)])
	before = _ledger(h)
	await h.call("focus_out_in", 1.5, "(alt-tab while choosing on the keyboard)")
	await h.call("secs", 0.6)
	h.call("check", str(l.get("_sel")) == y and h.call("focus_row") == y, "C302 B: selection and focus survive (sel %s focus %s, chose %s)" % [str(l.get("_sel")), h.call("focus_row"), y])
	await h.call("button", JOY_BUTTON_DPAD_UP, "pad resumes")
	h.call("check", Settings.last_input_pad, "C302 B: the prompts switch to the pad on its first button")
	var y1: String = h.call("focus_row")
	h.call("check", order.find(y1) == order.find(y) - 1, "C302 B: D-pad up moves on from the chosen row (%s -> %s)" % [y, y1])
	await h.call("button", JOY_BUTTON_DPAD_DOWN, "back")
	h.call("check", h.call("focus_row") == y and _same_wallet(before, _ledger(h)), "C302 B: back on the chosen row, nothing spent (%s)" % h.call("focus_row"))
	await _close_and_walk(h, "pad")

	# --- C: pad chooses, focus away, the mouse moves (no click), the pad confirms --------------
	await h.call("frames", 6)
	var z: String = await _choose(h, "pad", 1)
	l = h.call("ld")
	await h.call("focus_out_in", 1.5, "(alt-tab, back with the mouse)")
	await h.call("secs", 0.4)  # past InputDevice.WEAK_GRACE_S
	var vs: Vector2 = h.get_viewport().get_visible_rect().size
	await h.call("mouse_sweep", vs * 0.5, Vector2(14, 6), 6, "(84 px, no click)")
	h.call("check", not Settings.last_input_pad, "C302 C: a real mouse sweep switches the prompts to keyboard and mouse")
	h.call("check", h.call("focus_row") == z and str(l.get("_sel")) == z, "C302 C: the mouse move leaves the chosen row focused and selected (focus %s sel %s, chose %s)" % [h.call("focus_row"), str(l.get("_sel")), z])
	var b3: Dictionary = _ledger(h)
	await h.call("button", JOY_BUTTON_A, "pad confirms after the mouse")
	var a3: Dictionary = _ledger(h)
	h.call("check", Settings.last_input_pad, "C302 C: the pad A switches the prompts back")
	h.call("check", str(a3["did"]) == z and int(a3["ms"]) != int(b3["ms"]), "C302 C: A acts on the chosen row (%s, chose %s)" % [a3["did"], z])
	h.call("note", "C: cubes %.1f -> %.1f, parts %.1f -> %.1f" % [b3["cubes"], a3["cubes"], b3["parts"], a3["parts"]])
	await _close_and_walk(h, "pad")
	h.call("check", await h.call("lumi_moves"), "C302: the left stick walks Lumi at the end")

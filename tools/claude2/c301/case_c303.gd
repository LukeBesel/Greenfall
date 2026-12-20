extends RefCounted
## [C303] Recover a remapped action after a modal closes on a flight tick, pad only.
## Lumi's hop (action "jump", pad A shared with "interact") is rebound in the real Settings panel
## (pause -> Settings -> More settings -> Controls -> Jump's controller slot -> press a button),
## reached with the D-pad and A only. The pause menu opens while Lumi is in the air (the tree
## pauses on a flight tick) and closes with B while he is still in the air.
##  Leg 1: baseline A hop.
##  Leg 2: hop on A, pause in the air, rebind Jump to PADDLE2 (unbound), B closes in the air:
##         he lands with no extra hop; A no longer hops; PADDLE2 hops (the remap is live at once).
##  Leg 3: hop on PADDLE2 and KEEP it held, pause in the air, rebind Jump back to A, B closes in
##         the air, PADDLE2 still held: "jump" must not stay down on a button no longer bound
##         (no stuck hold), and A hops again after landing (recovered).
## No pointer or key event; UI methods are only observed.

const NEW_BTN := JOY_BUTTON_PADDLE2


static func motor(h: Node) -> SphereMotor:
	return (h.get("_w").get("patch") as Node).get("sphere_motor") as SphereMotor


static func grounded(h: Node) -> bool:
	return motor(h).grounded


## Frames until `pred` holds (max `n`), or -1.
static func until(h: Node, pred: Callable, n: int) -> int:
	for i: int in n:
		if pred.call():
			return i
		await h.call("frames", 1)
	return -1


## Takeoffs (grounded true -> false) over `s` seconds of frames.
static func takeoffs(h: Node, s: float) -> int:
	var n := 0
	var was: bool = grounded(h)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await h.call("frames", 1)
		var g: bool = grounded(h)
		if was and not g:
			n += 1
		was = g
	return n


static func pm(h: Node) -> Node:
	return h.get("_w").get("pause_menu")


static func sp(h: Node) -> SettingsPanel:
	return pm(h).get("_settings") as SettingsPanel


## D-pad `dir` until `pred` (on the focus owner) holds; at most `n` presses.
static func seek(h: Node, dir: JoyButton, pred: Callable, n: int, what: String) -> bool:
	for i: int in n:
		var f: Control = h.call("focus")
		if f != null and pred.call(f):
			return true
		await h.call("button", dir, "seek %s" % what, 3, 3)
	var ok: bool = h.call("focus") != null and pred.call(h.call("focus"))
	h.call("check", ok, "C303: the D-pad reaches %s (focus %s)" % [what, h.call("fname", h.call("focus"))])
	return ok


## Pause is open: go to Settings > More > Controls > Jump's controller slot, press it, then press
## `new_btn` to bind it. Returns when the capture ends.
static func rebind_jump(h: Node, new_btn: JoyButton) -> bool:
	var stb: Button = pm(h).get("_settings_btn")
	if not await seek(h, JOY_BUTTON_DPAD_DOWN, func(f: Control) -> bool: return f == stb, 12, "Settings"):
		return false
	await h.call("button", JOY_BUTTON_A, "open Settings", 3, 6)
	var s := sp(h)
	h.call("check", s.is_open, "C303: Settings opens on A")
	await h.call("frames", 4)
	if not bool(s.get("_more")):
		if not await seek(h, JOY_BUTTON_DPAD_DOWN, func(f: Control) -> bool: return f is Button and (f as Button).text.begins_with(TranslationServer.translate("More settings").left(8)), 30, "More settings"):
			return false
		await h.call("button", JOY_BUTTON_A, "More settings", 3, 6)
	for i: int in 6:
		if int(s.get("_tab")) == 3:
			break
		await h.call("action_button", "ui_tab_next", "next settings tab")
		await h.call("frames", 4)
	h.call("check", int(s.get("_tab")) == 3, "C303: RB reaches the Controls tab (%d)" % int(s.get("_tab")))
	var slots: Array = (s.get("_bind_buttons") as Dictionary).get("jump", [])
	if slots.size() < 2:
		h.call("check", false, "C303: the Controls tab lists Jump")
		return false
	var kb: Button = slots[0]
	var pad: Button = slots[1]
	if not await seek(h, JOY_BUTTON_DPAD_DOWN, func(f: Control) -> bool: return f == kb or f == pad, 80, "Jump's row"):
		return false
	if h.call("focus") == kb:
		await h.call("button", JOY_BUTTON_DPAD_RIGHT, "to the controller slot", 3, 3)
	h.call("check", h.call("focus") == pad, "C303: the focus is on Jump's controller slot (%s)" % h.call("fname", h.call("focus")))
	await h.call("button", JOY_BUTTON_A, "press the slot (capture)", 3, 6)
	h.call("check", str(s.get("_capture_action")) == "jump", "C303: the slot waits for a button (%s)" % str(s.get("_capture_action")))
	await h.call("secs", 0.3)  # past the 0.15 s capture guard
	await h.call("button", new_btn, "the new Jump button", 3, 6)
	h.call("check", str(s.get("_capture_action")) == "", "C303: the capture ended on the new button")
	h.call("note", "jump now bound to %s" % str(InputMap.action_get_events("jump").map(func(e: InputEvent) -> String: return e.as_text())))
	return h.call("pad_button_of", "jump") == new_btn


## B until the pause menu is closed (Settings back, then the menu).
static func close_all(h: Node) -> void:
	for i: int in 4:
		if not bool(pm(h).get("is_open")):
			break
		await h.call("button", JOY_BUTTON_B, "back / close", 2, 1)


## Hop with `b` (held `hold` frames, or left held when hold < 0) and wait until airborne.
static func hop(h: Node, b: JoyButton, hold: int) -> bool:
	h.call("raw_button", b, true)
	var f: int = await until(h, func() -> bool: return not grounded(h), 30)
	if hold >= 0:
		await h.call("frames", hold)
		h.call("raw_button", b, false)
	return f >= 0


static func run(h: Node) -> void:
	var w: Node = h.get("_w")
	var p: Node = w.get("patch")
	await h.call("secs", 1.0)
	h.call("check", grounded(h), "C303: Lumi stands at the start")
	h.call("note", "pad: jump %s, interact %s" % [h.call("bname", h.call("pad_button_of", "jump")), h.call("bname", h.call("pad_button_of", "interact"))])

	# --- Leg 1: baseline ---------------------------------------------------------------------
	h.call("check", await hop(h, JOY_BUTTON_A, 8), "C303 L1: A hops (baseline)")
	await until(h, func() -> bool: return grounded(h), 240)
	await h.call("secs", 0.3)

	# --- Leg 2: pause on a flight tick, rebind, close in the air -------------------------------
	h.call("check", await hop(h, JOY_BUTTON_A, 4), "C303 L2: A hops")
	await h.call("frames", 3)
	var air0: bool = not grounded(h)
	await h.call("button", JOY_BUTTON_START, "pause in the air", 2, 4)
	h.call("check", air0 and bool(pm(h).get("is_open")) and h.get_tree().paused, "C303 L2: Start opens the pause menu on a flight tick (airborne %s, open %s)" % [str(air0), str(pm(h).get("is_open"))])
	var carried0: int = (p.get("carried") as Array).size()
	var ok: bool = await rebind_jump(h, NEW_BTN)
	h.call("check", ok, "C303 L2: Jump is rebound to %s through the pad UI" % h.call("bname", NEW_BTN))
	h.call("check", h.call("pad_button_of", "interact") == JOY_BUTTON_A, "C303 L2: A still interacts")
	h.call("check", not grounded(h), "C303 L2: Lumi is still in the air while the menu is open (tree paused)")
	await close_all(h)
	var pre_land: bool = not grounded(h)
	h.call("trace", "L2 menu closed (airborne %s)" % str(pre_land))
	h.call("check", not bool(pm(h).get("is_open")) and not h.get_tree().paused, "C303 L2: B closes the menu")
	var land: int = await until(h, func() -> bool: return grounded(h), 300)
	h.call("check", land >= 0, "C303 L2: he lands after the menu (%d frames)" % land)
	h.call("check", await takeoffs(h, 0.8) == 0, "C303 L2: no extra hop from the closing B or a remembered press")
	h.call("check", (p.get("carried") as Array).size() == carried0, "C303 L2: the closing B (also Drop) dropped nothing")
	h.call("check", not await hop(h, JOY_BUTTON_A, 6), "C303 L2: A no longer hops after the remap")
	await h.call("secs", 0.6)
	h.call("check", await hop(h, NEW_BTN, 8), "C303 L2: the new button hops at once after the modal")
	await until(h, func() -> bool: return grounded(h), 240)
	await h.call("secs", 0.4)

	# --- Leg 3: hold the new button through a pause, rebind back to A, close in the air --------
	h.call("check", await hop(h, NEW_BTN, -1), "C303 L3: the new button hops (held)")
	await h.call("frames", 3)
	await h.call("button", JOY_BUTTON_START, "pause in the air, new Jump still held", 2, 4)
	ok = await rebind_jump(h, JOY_BUTTON_A)
	h.call("check", ok, "C303 L3: Jump is rebound back to A while %s is held" % h.call("bname", NEW_BTN))
	await close_all(h)
	h.call("trace", "L3 menu closed, %s still held (airborne %s)" % [h.call("bname", NEW_BTN), str(not grounded(h))])
	await h.call("frames", 4)
	var stuck_closed: bool = Input.is_action_pressed("jump")
	var hold_closed: bool = motor(h).jump_hold
	h.call("note", "L3 after close, old button held: jump pressed=%s, motor.jump_hold=%s" % [str(stuck_closed), str(hold_closed)])
	h.call("check", not stuck_closed, "C303 L3: Jump does not read as held through a button that is no longer bound")
	await until(h, func() -> bool: return grounded(h), 300)
	h.call("raw_button", NEW_BTN, false)
	await h.call("frames", 4)
	h.call("check", not Input.is_action_pressed("jump"), "C303 L3: Jump is up after the old button is let go")
	await h.call("secs", 0.4)
	h.call("check", await hop(h, JOY_BUTTON_A, 8), "C303 L3: A hops again (the remap recovered)")
	await until(h, func() -> bool: return grounded(h), 240)
	await h.call("secs", 0.3)
	h.call("check", not await hop(h, NEW_BTN, 6), "C303 L3: the old new button no longer hops")
	h.call("check", await h.call("lumi_moves"), "C303: the left stick walks Lumi at the end")

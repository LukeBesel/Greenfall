class_name PadOnly
extends RefCounted
## Dev: --pad-only sends everything the opening walk (tools/walk_opening.gd) and the full run
## (tools/full_run.gd) do as gamepad events, from the title screen to free play after the ending: Lumi by
## the left stick (its real angle, not eight directions), the beam on RT, A / X / B, the boost, and every
## list by the D-pad, the bumpers and A. --pad-device=N is the controller's number (default 0); with 1 or more a
## second, idle controller on number 0 keeps sending its stick's small resting values.
##
## While it is on the run fails at its end for each of these:
##   - a key, mouse button or mouse motion reached the window;
##   - a text or badge on screen named a key or the mouse (every label, button, badge and 3D text is read
##     about once a real second, and every toast as it comes);
##   - the prompts fell back to keyboard badges, or followed the idle controller.
## It never calls a screen's own functions to get to a button: it looks for the shortest way over the
## focus neighbours and presses it, one D-pad step at a time. "[pad-only]" lines tell each menu action's
## presses, and a table at the end compares them with keyboard and mouse.
##
## From the title: `-- --menu --intro --pad-only --save-dir=NEW --walk-opening ...` presses PLAY (or
## CONTINUE when the folder has a save, with --full-run). Without --menu it starts in the world.

const TAG: String = "[pad-only]"
const KEYS: Dictionary = {KEY_ENTER: "ui_accept", KEY_SPACE: "ui_accept", KEY_ESCAPE: "ui_cancel",
	KEY_UP: "ui_up", KEY_DOWN: "ui_down", KEY_LEFT: "ui_left", KEY_RIGHT: "ui_right"}
const STEPS: Dictionary = {"ui_up": SIDE_TOP, "ui_down": SIDE_BOTTOM, "ui_left": SIDE_LEFT, "ui_right": SIDE_RIGHT}
## A key named after a verb: "Press E", "Hold F". A, B, X and Y are pad buttons too.
const KEY_AFTER_VERB: String = "(?<![A-Za-z])(?:[Pp]ress|[Hh]old|[Tt]ap|[Uu]se|[Hh]it) ([C-WZ]|[0-9])(?![A-Za-z0-9])"
const MAX_STEPS: int = 60

static var on: bool = false
static var device: int = 0
static var hops_refused: int = 0  ## a hop A could not do: a "use" target was in reach (tools/walk_opening.gd)

static var _tree: SceneTree
static var _titled: bool = false
static var _bad: Array[String] = []
static var _bad_n: int = 0
static var _named: Dictionary = {}  # text on screen that names a key -> where
static var _flips: int = 0
static var _wrong_device: int = 0
static var _events: int = 0
static var _reads: int = 0
static var _presses: Dictionary = {}  # button name -> times pressed
static var _table: Dictionary = {}  # menu action -> [times, presses, most, keyboard and mouse presses]
static var _stick := Vector2.ZERO
static var _re: RegEx
static var _re_verb: RegEx


## Reads the flag; safe to call more than once.
static func start(tree: SceneTree) -> void:
	if on or not DevHooks.has("pad-only"):
		return
	on = true
	_tree = tree
	device = maxi(0, int(DevHooks.get_f("pad-device", 0.0)))
	WalkOpening._pad = true
	_re = RegEx.new()
	# "Wheel" is also on finds and at the fairground: the mouse's own only with its verb or side.
	_re.compile(WalkPad.KEY_WORDS.replace("|Wheel|wheel)", ")") + "|[Ww]heel (?:up|down)|[Ss]croll")
	_re_verb = RegEx.new()
	_re_verb.compile(KEY_AFTER_VERB)
	tree.root.window_input.connect(_seen)
	Settings.input_device_changed.connect(func(pad: bool) -> void:
		if not pad:
			_flips += 1)
	EventBus.toast.connect(func(t: String, _k: String) -> void: _read_text(t, "a toast"))
	var tick := Timer.new()
	tick.name = "PadOnlyTick"
	tick.process_mode = Node.PROCESS_MODE_ALWAYS
	tick.ignore_time_scale = true
	tick.wait_time = 1.0
	tick.timeout.connect(_tick)
	tree.root.add_child.call_deferred(tick)
	tick.ready.connect(tick.start)
	print("%s controller %d only%s" % [TAG, device, ", another one idle on 0" if device > 0 else ""])


# --- What the window saw, what the screen says --------------------------------------------------

static func _seen(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
		_events += 1
	elif ev is InputEventKey or ev is InputEventMouse:
		_bad_n += 1
		if _bad.size() < 12:
			_bad.append(ev.as_text())


static func _tick() -> void:
	if device > 0:  # the idle one's sticks never rest at exactly nothing
		for ax: int in 4:
			_motion(ax as JoyAxis, randf_range(-0.04, 0.04), 0)
	if not Settings.last_input_pad:
		if _events > 20:
			_flips += 1
	elif Settings.last_pad_device != device:
		_wrong_device += 1
	read_screen()


static func _read_text(t: String, where: String) -> void:
	if t == "" or _named.has(t):
		return
	for nm: String in WalkPad._song_names():
		t = t.replace(nm, "")
	t = t.replace("Click and hold [", "Hold [")  # a stick's own button (systems/glim/glim_guide.gd)
	var m: RegExMatch = _re.search(t)
	if m == null:
		m = _re_verb.search(t)
	if m:
		_named[t] = "'%s' in \"%s\" (%s)" % [m.get_string(), t.replace("\n", " ").left(90), where]
		print("%s NAMES A KEY: %s" % [TAG, _named[t]])


## Every text and badge on screen now.
static func read_screen() -> void:
	if not Settings.last_input_pad:  # before the first press the title may still show keys
		return
	_reads += 1
	for kind: String in ["Label", "Button", "RichTextLabel", "Label3D"]:
		for n: Node in _tree.root.find_children("*", kind, true, false):
			if not (n.call("is_visible_in_tree") as bool) or float((n.get("modulate") as Color).a) < 0.05:
				continue
			_read_text((n as RichTextLabel).get_parsed_text() if n is RichTextLabel else str(n.get("text")), str(n.name))
	for n: Node in _tree.root.find_children("*", "PromptGlyph", true, false):
		var g := n as PromptGlyph
		if g == null or not g.is_visible_in_tree():
			continue
		var made: bool = g.action.begins_with("@") or g.action.begins_with("#") or g.action == ""
		if not g.pad() or (not made and not PromptGlyph.has_binding(g.action, true)):
			var k: String = "badge " + g.action
			if not _named.has(k):
				_named[k] = "a keyboard badge for '%s' (%s)" % [g.action, g.get_path()]
				print("%s NAMES A KEY: %s" % [TAG, _named[k]])


## What holds the screen now, for a report: the pause, an open page and every shown layer over the HUD.
static func screens(w: Node) -> String:
	var out: PackedStringArray = ["paused" if w.get_tree().paused else "running"]
	var doc := w.get("doc_view") as DocumentView
	if doc and doc.is_open:
		out.append("the page '%s' is open" % doc._title.text)
	for n: Node in w.get_tree().root.find_children("*", "CanvasLayer", true, false):
		if "is_open" in n and bool(n.get("is_open")):
			out.append("%s is open" % n.name)
	if StoryScene.busy(w):
		out.append("a story scene plays")
	var f := w.get_viewport().gui_get_focus_owner()
	out.append("focus %s" % _name(f))
	return ", ".join(out)


# --- Sending ------------------------------------------------------------------------------------

static func _motion(axis: JoyAxis, v: float, dev: int) -> void:
	var m := InputEventJoypadMotion.new()
	m.device = dev
	m.axis = axis
	m.axis_value = v
	Input.parse_input_event(m)


## The left stick, with the values in between that a real one sends.
static func stick(v: Vector2) -> void:
	v = v.limit_length(1.0)
	if v.is_equal_approx(_stick):
		return
	var from := _stick
	_stick = v
	for part: float in [0.35, 0.7, 1.0]:
		var at := from.lerp(v, part)
		_motion(JOY_AXIS_LEFT_X, at.x, device)
		_motion(JOY_AXIS_LEFT_Y, at.y, device)
	Input.flush_buffered_events()


## Counts a press of `ev` for the table (tools/walk_opening.gd calls it for each it sends).
static func count(ev: InputEvent) -> void:
	var nm: String = PadGlyphs.event_name(ev)
	_presses[nm] = int(_presses.get(nm, 0)) + 1


static func total() -> int:
	var n: int = 0
	for k: String in _presses:
		n += int(_presses[k])
	return n


## `presses` went into `what`, where keyboard and mouse need `keys`.
static func note(what: String, presses: int, keys: int, detail: String = "") -> void:
	var row: Array = _table.get(what, [0, 0, 0, keys])
	_table[what] = [int(row[0]) + 1, int(row[1]) + presses, maxi(int(row[2]), presses), keys]
	print("%s %s%s: %d presses (keyboard and mouse %d)" % [TAG, what, " " + detail if detail != "" else "", presses, keys])


## What a pad player presses where the walk would press this key.
static func key(code: Key) -> void:
	if not KEYS.has(code):
		WalkOpening._check(false, "pad: no button stands for the key %s" % OS.get_keycode_string(code))
		return
	await WalkOpening._tap_ui(KEYS[code])
	await WalkOpening._frames(6)


# --- Lists and buttons --------------------------------------------------------------------------

static func _focus() -> Control:
	return _tree.root.gui_get_focus_owner()


static func _name(c: Control) -> String:
	if c == null:
		return "nothing"
	return "%s '%s'" % [c.name, str(c.get("text")).left(24)] if "text" in c and str(c.get("text")) != "" else str(c.name)


## The shortest D-pad way from the focus to `to` over the live focus neighbours. ["-"] = none.
static func _way(to: Control) -> Array[String]:
	var from := _focus()
	var none: Array[String] = ["-"]
	if from == null:
		return none
	var came: Dictionary = {from: []}
	var queue: Array[Control] = [from]
	while not queue.is_empty():
		var at: Control = queue.pop_front()
		if at == to:
			var out: Array[String] = []
			out.assign(came[at])
			return out
		for act: String in STEPS:
			var n: Control = at.find_valid_focus_neighbor(STEPS[act])
			if n != null and not came.has(n):
				came[n] = (came[at] as Array) + [act]
				queue.append(n)
	return none


## Moves the focus to `c` with the D-pad. False (and a failure) when it cannot be reached.
static func reach(c: Control) -> bool:
	for k: int in MAX_STEPS:
		if not is_instance_valid(c) or not c.is_visible_in_tree():
			WalkOpening._check(false, "pad: the button went away on the way to it")
			return false
		var at := _focus()
		if at == c:
			return true
		if at == null:  # any direction takes a lost focus back
			await WalkOpening._tap_ui("ui_down")
			if _focus() == null:
				WalkOpening._check(false, "pad: nothing has the focus and the D-pad does not bring it back, wanted %s" % _name(c))
				return false
			continue
		var way := _way(c)
		if way == ["-"]:
			WalkOpening._check(false, "pad: the D-pad has no way from %s to %s" % [_name(at), c.get_path()])
			return false
		await WalkOpening._tap_ui(way[0])
		if _focus() == at:  # the screen kept that step for itself, or a list was built again
			await WalkOpening._frames(4)
	WalkOpening._check(false, "pad: %d D-pad steps did not reach %s (focus on %s)" % [MAX_STEPS, _name(c), _name(_focus())])
	return false


## What a click on `c` is on a controller: the bumpers for a workbench tab, else the D-pad and A.
static func press(c: Control) -> void:
	if c == null or not c.is_visible_in_tree():
		WalkOpening._check(false, "pad: the control is not on screen")
		return
	var n0: int = total()
	var scr: Node = c
	while scr != null and not scr is UpgradesScreen:
		scr = scr.get_parent()
	if scr != null and (scr as UpgradesScreen)._tab_buttons.has(c):
		await _bench_tab(scr as UpgradesScreen, str(UpgradesScreen.TABS[(scr as UpgradesScreen)._tab_buttons.find(c)]["id"]))
		note("a workbench tab", total() - n0, 1)
		return
	if c.focus_mode == Control.FOCUS_NONE:
		WalkOpening._check(false, "pad: %s takes no focus, so a controller cannot press it" % c.get_path())
		return
	var what: String = _name(c)
	if not await reach(c):
		return
	await WalkOpening._linger("click")
	await WalkOpening._tap_ui("ui_accept")
	note("a button in a list or menu", total() - n0, 1, what)
	await WalkOpening._secs(0.3)


static func _bench_tab(scr: UpgradesScreen, id: String) -> void:
	var order: Array[String] = []
	for i: int in UpgradesScreen.TABS.size():
		if (scr._tab_buttons[i] as Control).visible:
			order.append(str(UpgradesScreen.TABS[i]["id"]))
	var steps: int = wrapi(order.find(id) - order.find(scr._tab), 0, order.size())
	var act: String = "ui_tab_next" if steps <= order.size() / 2 else "ui_tab_prev"
	for k: int in order.size():
		if scr._tab == id:
			break
		await WalkOpening._tap_ui(act)
	WalkOpening._check(scr._tab == id, "pad: the bumpers reach the workbench's %s tab" % id)


## Buys or uses row `id` of an open list: left and right for its category, up and down, then A.
static func row(ld: ListDetail, id: String) -> void:
	var n0: int = total()
	for k: int in 20:
		if not ld._find(id).is_empty():
			break
		await WalkOpening._secs(0.2)
	var it: Dictionary = ld._find(id)
	if it.is_empty():
		WalkOpening._check(false, "bench: no row %s on the open tab" % id)
		return
	var cat: String = str(it.get("cat", ""))
	var clicks: int = 1 if ld._cat == cat else 2  # the price, and the category before it
	if ld._cat != cat and ld._cat_btns.has(cat):
		if _focus() == null or not ld._rows.values().has(_focus()):
			if ld.first_button() == null or not await reach(ld.first_button()):
				return
		var ids: Array = ld._cat_btns.keys()
		var steps: int = wrapi(ids.find(cat) - ids.find(ld._cat), 0, ids.size())
		for k: int in ids.size():
			if ld._cat == cat:
				break
			await WalkOpening._tap_ui("ui_right" if steps <= ids.size() / 2 else "ui_left")
			await WalkOpening._frames(4)
	var b := ld._rows.get(id) as Button
	WalkOpening._check(b != null, "pad: left and right show the category of %s" % id)
	if b == null or not await reach(b):
		return
	await WalkOpening._linger("click")
	await WalkOpening._tap_ui("ui_accept")
	note("a row of the workbench or Bot Bay", total() - n0, clicks, id)
	await WalkOpening._secs(0.3)


# --- The title ----------------------------------------------------------------------------------

## From ui/main_menu.gd: presses the button the title offers, once in a run (later visits belong to the
## walk's own Quit and Continue).
static func title(menu: Node) -> void:
	if _titled:
		return
	_titled = true
	start(menu.get_tree())
	var going := func() -> bool: return is_instance_valid(menu) and menu.get("_play") is Button or is_instance_valid(menu) and menu.get("_continue") is Button
	for k: int in 1200:
		if going.call() and not Loader.busy() and not bool(menu.get("building")):
			break
		await _tree.create_timer(0.25, true, false, true).timeout
	await _tree.create_timer(1.5, true, false, true).timeout
	var cont := menu.get("_continue") as Button
	var b: Button = cont if cont != null and cont.is_visible_in_tree() else menu.get("_play") as Button
	WalkOpening._tree = _tree
	var n0: int = total()
	var had := _focus()
	WalkOpening._check(had == b, "title: the focus is already on %s (%s)" % [_name(b), _name(had)])
	if b == null or not await reach(b):
		finish()
		_tree.quit(1)
		return
	DevHooks.args.erase("menu")
	await WalkOpening._tap_ui("ui_accept")
	if b != cont:  # a new game asks for a name first
		await _tree.create_timer(1.0, true, false, true).timeout
		var box: Control = (menu.get("_picker") as ProfilePicker)._dialog if is_instance_valid(menu) else null
		var go: Button = null
		for n: Node in box.find_children("*", "Button", true, false) if box != null else []:
			if (n as Button).text == box.tr("Play"):
				go = n
		WalkOpening._check(go != null and _focus() == go, "title: the name box opens with the focus on Play (%s)" % _name(_focus()))
		read_screen()
		if go != null and await reach(go):
			await WalkOpening._tap_ui("ui_accept")
	WalkOpening._check(Settings.last_input_pad and Settings.last_pad_device == device, "title: the game follows controller %d" % device)
	note("the title to the game", total() - n0, 1)
	if b != cont:
		DevHooks.args["fresh"] = ""  # what the opening walk asks for; the folder had no save


# --- The end ------------------------------------------------------------------------------------

static func finish() -> void:
	if not on:
		return
	stick(Vector2.ZERO)
	var line: PackedStringArray = []
	for k: String in _presses:
		line.append("%s %d" % [k, _presses[k]])
	print("%s buttons pressed: %s" % [TAG, ", ".join(line)])
	print("%s hops held back because A would have used something: %d" % [TAG, hops_refused])
	for k: String in _table:
		var r: Array = _table[k]
		print("%s %s: %d times, %.1f presses on average, %d at most; keyboard and mouse %d" % [TAG, k, r[0], float(r[1]) / float(r[0]), r[2], r[3]])
	WalkOpening._check(_events > 50, "pad only: played with joypad events (%d reached the window)" % _events)
	WalkOpening._check(_bad_n == 0, "pad only: no key or mouse event was sent (%d%s)" % [_bad_n, ": " + ", ".join(_bad) if _bad_n > 0 else ""])
	WalkOpening._check(_named.is_empty(), "pad only: no text on screen named a key in %d looks%s" % [_reads, "" if _named.is_empty() else " (" + "; ".join(_named.values()) + ")"])
	WalkOpening._check(_flips == 0, "pad only: the prompts never fell back to keys (%d)" % _flips)
	WalkOpening._check(_wrong_device == 0, "pad only: the game kept following controller %d (%d looks at another)" % [device, _wrong_device])

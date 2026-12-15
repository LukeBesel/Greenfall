extends Node
## [menus] Menu walk: the title menu, the pause menu and Settings played with a real keyboard,
## mouse and controller (InputEvents through Input.parse_input_event, as a player sends them),
## checked by behaviour only (focus, visibility, layout bounds, open / close, values that change),
## never by colours or wording, so a restyled menu passes as long as it still works. Controls are
## found by class, visibility and focus; the only names used are the ones the menus already have
## (title `Continue`, `Play`, `Profile%d`; pause `FilmBtn`, `PhotoBtn`, `RadioBtn`, `KeepsakesBtn`)
## and the translated words "Settings", "Resume" and "More settings" to tell those items apart.
##
## Title: `godot --headless --path . -- --menu --walk-menus --save-dir=NAME` (it writes and erases
## the profiles of that save dir):
##   - first launch, then with two profiles played: the focus starts on the top item; Down / Up on
##     the keyboard, the d-pad and the left stick visit every shown item in screen order and wrap;
##     the focus is never on a hidden or disabled control;
##   - Settings opens with Enter and with A; on Basics and then on every tab (via "More settings",
##     switched with E / Q and RB / LB) Down walks every row and wraps, the focused control always
##     fully inside the scroll area and the screen; Left / Right changes a slider's value and a
##     cycler's text and the other way puts it back (Language and Renderer are left alone: they
##     reload the menu / write user://renderer_override.cfg); Esc and B close it and the focus is
##     back on the Settings item.
## In game: `godot --headless --path . -- --fresh --orbit --no-intro --walk-menus --save-dir=NAME`:
##   - once Lumi takes input: Esc and Start open the pause menu and pause the tree; the focus starts
##     on the top button; Down / Up (keys, d-pad) visit every shown button and wrap; hidden buttons
##     never get the focus; Settings opens (Enter, A) and closes (Esc, B) back to the pause menu
##     with the focus on Settings; Esc, B and Start close the menu, the tree runs again and Lumi
##     takes input; a mouse click on Resume closes it too.
## Both: at 1280x720, 1440x900 and 1920x1080, at interface scale 1 and 1.5, every shown Button,
## Label and slider of the menu and of every Settings view lies inside the screen and no two shown
## buttons overlap.
## Prints [walk-menus] lines and a final PASS / FAIL; exit 1 on a failure. In tools/check_exit.sh.

const TAG: String = "[walk-menus]"
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
const SCALES: Array[float] = [1.0, 1.5]
## Down presses before a walk that has not come back to its start counts as stuck.
const MAX_STEPS: int = 90
## Pixels of slack on bounds (sub-pixel layout, 1 px borders).
const TOL: float = 1.5
## Overlaps thinner than this (px on the short side) are seams, not overlaps (as tools/ui_audit.gd).
const OVERLAP_MIN: float = 4.0

const KEYS: Dictionary = {"up": KEY_UP, "down": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT,
	"accept": KEY_ENTER, "back": KEY_ESCAPE, "next": KEY_E, "prev": KEY_Q}
const PAD: Dictionary = {"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN, "left": JOY_BUTTON_DPAD_LEFT,
	"right": JOY_BUTTON_DPAD_RIGHT, "accept": JOY_BUTTON_A, "back": JOY_BUTTON_B,
	"next": JOY_BUTTON_RIGHT_SHOULDER, "prev": JOY_BUTTON_LEFT_SHOULDER, "start": JOY_BUTTON_START}

var _fails: Array[String] = []
var _passes: int = 0
## Screen sizes (in interface units) whose Settings rows were walked in the layout pass.
var _walked: Dictionary = {}


func _ready() -> void:
	name = "WalkMenus"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	# The walks run in the project's window size at interface scale 1 (a headless window starts
	# taller, where no list would need to scroll); the layout pass tries the others.
	get_tree().root.size = SIZES[0]
	Settings.ui_scale = 1.0
	Settings.apply_ui_scale()
	if SaveManager.dev_dir == "":
		_check(false, "needs --save-dir=NAME (the title part writes and erases profiles there)")
	elif DevHooks.has("menu"):
		await _title_part()
	else:
		await _game_part()
	var root: Window = get_tree().root
	root.size = SIZES[0]
	Settings.ui_scale = 1.0
	Settings.apply_ui_scale()
	if _fails.is_empty():
		print("%s PASS (%d checks)" % [TAG, _passes])
	else:
		print("%s FAIL (%d of %d checks): %s" % [TAG, _fails.size(), _passes + _fails.size(), "; ".join(_fails)])
	get_tree().quit(0 if _fails.is_empty() else 1)


# --- Title -------------------------------------------------------------------------------

func _title_part() -> void:
	_erase_profiles()
	# 1. First launch: PLAY, Settings, Quit.
	var m: Node = await _title()
	if m == null:
		return
	var items: Array[Control] = _title_items(m)
	print("%s title, first launch: %d items %s" % [TAG, items.size(), _names(items)])
	_check(items.size() >= 2, "first launch: the title shows its menu (%d items)" % items.size())
	if items.size() >= 2:
		_check(_focus() == items[0], "first launch: the focus starts on the top item (%s, on %s)" % [_nm(items[0]), _nm(_focus())])
		await _walk_items(items, "keys", "title first launch")
	# 2. Two profiles played: CONTINUE, the other profile, NEW PROFILE, PROFILES, SETTINGS, QUIT.
	_write_save(1, 3000.0)
	_write_save(2, 5400.0)
	m = await _title()
	if m == null:
		return
	items = _title_items(m)
	print("%s title, two profiles played: %d items %s" % [TAG, items.size(), _names(items)])
	_check(m.find_child("Continue", true, false) != null and m.find_child("Profile2", true, false) != null, "two profiles played: CONTINUE and the other profile's button are there")
	if items.size() >= 2:
		_check(_focus() == items[0], "the focus starts on the top item (%s, on %s)" % [_nm(items[0]), _nm(_focus())])
		for via: String in ["keys", "pad", "stick"]:
			await _walk_items(items, via, "title")
	var set_item: Control = _item_named(items, "Settings")
	_check(set_item != null, "the title has a Settings item")
	var sp: SettingsPanel = _find_settings(m)
	_check(sp != null, "the title has a Settings screen")
	if set_item != null and sp != null:
		await _settings_round(sp, items, set_item, "title", true)
		await _layout_pass("title", [_ui_root(items[0])], items, set_item, sp)
	_erase_profiles()


## The title screen built anew, faded in and given the focus.
func _title() -> Node:
	get_tree().change_scene_to_file(PauseMenu.TITLE_SCENE)
	for k: int in 1200:
		await _wait(0.1)
		var cs: Node = get_tree().current_scene
		if cs == null or cs.scene_file_path != PauseMenu.TITLE_SCENE or Loader.busy():
			continue
		var anchor: Control = _title_anchor(cs)
		if anchor != null and anchor.is_visible_in_tree() and _alpha(anchor) > 0.95:
			await _wait(0.4)  # deferred focus, the last of a fade
			return cs
	_check(false, "the title screen comes up with its menu (no Continue / Play button shown)")
	return null


func _title_anchor(m: Node) -> Control:
	for nm: String in ["Continue", "Play", "Profile1", "Profile2", "Profile3"]:
		var c: Control = m.find_child(nm, true, false) as Control
		if c != null and c.is_visible_in_tree():
			return c
	return null


## The title's menu: the shown focusable buttons of the smallest container round Continue / Play
## that holds more than one, top to bottom.
func _title_items(m: Node) -> Array[Control]:
	var anchor: Control = _title_anchor(m)
	if anchor == null:
		return []
	var p: Node = anchor.get_parent()
	while p is Control and _buttons_under(p).size() < 2:
		p = p.get_parent()
	return _buttons_under(p) if p is Control else ([anchor] as Array[Control])


## The topmost Control above `c` (the title's interface root).
func _ui_root(c: Control) -> Control:
	var r: Control = c
	while r.get_parent() is Control:
		r = r.get_parent() as Control
	return r


func _erase_profiles() -> void:
	for n: int in range(1, SaveManager.PROFILES + 1):
		SaveManager.delete_profile(n)
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()


func _write_save(n: int, played: float) -> void:
	var d: Dictionary = GameState.to_dict()
	d["stats"] = {"time_played": played}
	d["saved_unix"] = Time.get_unix_time_from_system()
	DirAccess.make_dir_recursive_absolute(SaveManager.profile_dir(n))
	SaveManager.write_dict(SaveManager.profile_dir(n).path_join("slot_0.save"), d)


# --- In game -----------------------------------------------------------------------------

func _game_part() -> void:
	var so: Node = await _world()
	if so == null:
		_check(false, "the world comes up and Lumi takes input (waited 10 min)")
		return
	var w: Node = so.get("w")
	var pm: PauseMenu = _find_class(w, "PauseMenu") as PauseMenu
	_check(pm != null, "the game has a pause menu")
	if pm == null:
		return
	# Esc opens it and pauses the tree.
	await _press("keys", "back")
	await _until(func() -> bool: return _pm_open(pm), 1.5)
	await _settle()
	_check(_pm_open(pm) and get_tree().paused, "Esc opens the pause menu and pauses the game (open %s, paused %s)" % [_pm_open(pm), get_tree().paused])
	var items: Array[Control] = _buttons_under(pm)
	print("%s pause menu: %d buttons shown %s" % [TAG, items.size(), _names(items)])
	_check(items.size() >= 2, "the pause menu shows its buttons (%d)" % items.size())
	if items.size() < 2:
		return
	_check(_focus() == items[0], "the focus starts on the top button (%s, on %s)" % [_nm(items[0]), _nm(_focus())])
	var resume: Control = _item_named(items, "Resume")
	if resume == null:
		resume = items[0]
	for nm: String in ["FilmBtn", "PhotoBtn", "RadioBtn", "KeepsakesBtn"]:
		var b: Control = pm.find_child(nm, true, false) as Control
		if b == null:
			print("%s note: no %s in the pause menu" % [TAG, nm])
		else:
			print("%s %s is %s" % [TAG, nm, "shown" if b.is_visible_in_tree() else "hidden (the walk must never land on it)"])
	for via: String in ["keys", "pad"]:
		await _walk_items(items, via, "pause")
	var set_item: Control = _item_named(items, "Settings")
	if set_item == null and pm.get("_settings_btn") is Control:
		set_item = pm.get("_settings_btn")
	_check(set_item != null, "the pause menu has a Settings button")
	var sp: SettingsPanel = _find_settings(pm)
	_check(sp != null, "the pause menu has a Settings screen")
	if set_item != null and sp != null:
		await _settings_round(sp, items, set_item, "pause", false)
		_check(_pm_open(pm) and get_tree().paused, "after Settings the pause menu is still open and the game still paused")
	# Esc closes it: the game runs again and Lumi takes input.
	await _press("keys", "back")
	await _until(func() -> bool: return not _pm_open(pm), 1.5)
	await _wait(0.3)
	_check(not _pm_open(pm) and not get_tree().paused and _input_on(so), "Esc closes the pause menu: the game runs and Lumi takes input (open %s, paused %s, input %s)" % [_pm_open(pm), get_tree().paused, _input_on(so)])
	# The controller: Start opens, B closes; Start opens, Start closes.
	for close_with: String in ["back", "start"]:
		await _press("pad", "start")
		await _until(func() -> bool: return _pm_open(pm), 1.5)
		await _settle()
		_check(_pm_open(pm) and get_tree().paused and _focus_ok(_focus(), pm), "Start opens the pause menu, pauses the game and focuses a shown button (focus on %s)" % _nm(_focus()))
		await _press("pad", close_with)
		await _until(func() -> bool: return not _pm_open(pm), 1.5)
		await _wait(0.3)
		_check(not _pm_open(pm) and not get_tree().paused and _input_on(so), "%s closes it and the game runs again" % ("B" if close_with == "back" else "Start"))
	# A mouse click on Resume.
	await _press("keys", "back")
	await _until(func() -> bool: return _pm_open(pm), 1.5)
	await _settle()
	resume = _item_named(_buttons_under(pm), "Resume")
	if resume == null:
		resume = _buttons_under(pm)[0] if not _buttons_under(pm).is_empty() else null
	await _click(resume)
	await _until(func() -> bool: return not _pm_open(pm), 1.5)
	await _wait(0.3)
	_check(resume != null and not _pm_open(pm) and not get_tree().paused and _input_on(so), "a mouse click on Resume closes the menu and the game runs again (open %s, paused %s)" % [_pm_open(pm), get_tree().paused])
	await _layout_pass("pause", [pm], [], null, sp, pm)


## The slice on the globe once it is built and Lumi takes input (as tools/walk_jump.gd waits).
func _world() -> Node:
	for k: int in 1200:
		await _wait(0.5)
		var cs: Node = get_tree().current_scene
		var so: Node = cs.get("orbit") if cs != null and "orbit" in cs else null
		if so == null or so.get("w") == null:
			continue
		var w: Node = so.get("w")
		if bool(w.get("building")) or w.get("patch") == null or so.get("hub_frame") == null:
			continue
		if _input_on(so) and not Loader.busy():
			await _wait(1.0)
			return so
	return null


func _input_on(so: Node) -> bool:
	var p: Node = (so.get("w") as Node).get("patch")
	return p != null and p.get("input") is PlayerInput and (p.get("input") as PlayerInput).enabled


func _pm_open(pm: PauseMenu) -> bool:
	return pm.is_open and _visible_root(pm)


static func _visible_root(n: Node) -> bool:
	for c: Node in n.get_children():
		if c is CanvasItem and (c as CanvasItem).visible:
			return true
	return false


# --- Settings ------------------------------------------------------------------------------

## Opens Settings from `set_item` with Enter, walks it (rows, values, tabs), closes it with Esc;
## opens it with A, closes it with B. The focus must be back on `set_item` each time.
func _settings_round(sp: SettingsPanel, items: Array[Control], set_item: Control, where: String, full: bool) -> void:
	await _focus_to(set_item, items, where)
	if _focus() != set_item:
		return
	await _press("keys", "accept")
	await _until(func() -> bool: return _sp_open(sp) and _focus_ok(_focus(), sp), 1.5)
	await _settle()
	_check(_sp_open(sp), "%s: Enter on Settings opens Settings" % where)
	_check(_focus_ok(_focus(), sp), "%s: the focus is on a shown control in Settings (%s)" % [where, _nm(_focus())])
	if not _sp_open(sp):
		return
	if full:
		await _settings_walk(sp, where)
	else:
		var tabs: Array[Button] = _tabs(sp)
		if tabs.size() <= 1:
			await _rows_walk(sp, where + " settings Basics", false)
	await _press("keys", "back")
	await _until(func() -> bool: return not _sp_open(sp), 1.5)
	await _settle()
	_check(not _sp_open(sp), "%s: Esc closes Settings" % where)
	_check(_focus() == set_item, "%s: after Esc the focus is back on Settings (on %s)" % [where, _nm(_focus())])
	if _focus() != set_item:
		await _focus_to(set_item, items, where)
	await _press("pad", "accept")
	await _until(func() -> bool: return _sp_open(sp) and _focus_ok(_focus(), sp), 1.5)
	await _settle()
	_check(_sp_open(sp) and _focus_ok(_focus(), sp), "%s: A on Settings opens Settings with the focus inside (%s)" % [where, _nm(_focus())])
	await _press("pad", "back")
	await _until(func() -> bool: return not _sp_open(sp), 1.5)
	await _settle()
	_check(not _sp_open(sp), "%s: B closes Settings" % where)
	_check(_focus() == set_item, "%s: after B the focus is back on Settings (on %s)" % [where, _nm(_focus())])


## Basics (alone, as Settings opens), "More settings", then every tab: rows walked, values changed
## and put back, tabs switched with E and RB, and back with Q and LB.
func _settings_walk(sp: SettingsPanel, where: String) -> void:
	var tabs: Array[Button] = _tabs(sp)
	if tabs.size() <= 1:
		var seen: Array[Control] = await _rows_walk(sp, where + " settings Basics", true)
		var more: Button = _more_button(sp)
		_check(more != null and more in seen, "%s settings: Basics has a \"More settings\" row the walk reaches" % where)
		if more == null:
			return
		await _focus_to(more, [], where + " settings")
		await _press("keys", "accept")
		await _until(func() -> bool: return _tabs(sp).size() >= 2, 1.0)
		await _settle()
		tabs = _tabs(sp)
		_check(tabs.size() >= 2 and _focus_ok(_focus(), sp), "%s settings: \"More settings\" shows the tabs (%d) with the focus in Settings (%s)" % [where, tabs.size(), _nm(_focus())])
	var n: int = tabs.size()
	var k: int = _tab_index(tabs)
	_check(n >= 2 and k >= 0, "%s settings: one tab is selected (%d of %d)" % [where, k, n])
	if n < 2 or k < 0:
		return
	for step: int in n:
		await _rows_walk(sp, "%s settings %s" % [where, _tab_name(tabs[k])], true)
		var via: String = "keys" if step % 2 == 0 else "pad"
		var sig: String = _page_sig(sp)
		await _press(via, "next")
		await _settle()
		tabs = _tabs(sp)
		var k2: int = _tab_index(tabs)
		_check(k2 == (k + 1) % n and _page_sig(sp) != sig and _focus_ok(_focus(), sp),
			"%s settings: %s goes from %s to the next tab (%s, its rows shown, focus on %s)" % [where, "E" if via == "keys" else "RB", _tab_name(tabs[k]), _tab_name(tabs[k2]) if k2 >= 0 else "none", _nm(_focus())])
		if k2 < 0:
			return
		k = k2
	for via: String in ["keys", "pad"]:
		await _press(via, "prev")
		await _settle()
		tabs = _tabs(sp)
		var k3: int = _tab_index(tabs)
		_check(k3 == wrapi(k - 1, 0, n) and _focus_ok(_focus(), sp), "%s settings: %s goes back a tab (%s)" % [where, "Q" if via == "keys" else "LB", _tab_name(tabs[k3]) if k3 >= 0 else "none"])
		if k3 < 0:
			return
		k = k3
	for i: int in n:  # back to Basics, so Settings opens on Basics alone next time
		if _tab_index(_tabs(sp)) <= 0:
			break
		await _press("keys", "prev")
		await _settle()


## Walks Down from the focused control until it comes back. Every stop: a shown, enabled control
## of Settings, fully inside the screen and (in the list) inside the scroll area. With `values`,
## Left / Right on each list row (sliders change value, cyclers change text, then come back).
## Every row of the list must be visited. Returns the controls visited.
func _rows_walk(sp: SettingsPanel, where: String, values: bool) -> Array[Control]:
	var start: Control = _focus()
	var seen: Array[Control] = []
	if not _focus_ok(start, sp):
		_check(false, "%s: the walk starts on a shown control in Settings (on %s)" % [where, _nm(start)])
		return seen
	var scroll: ScrollContainer = _scroll_of_page(sp)
	var bands: Array[float] = _row_bands(scroll)
	var stats: Dictionary = {"sliders": 0, "cyclers": 0, "skipped": [], "bad": 0}
	var f: Control = start
	var steps: int = 0
	var back: bool = false
	while steps < MAX_STEPS:
		if not await _in_bounds(f, where, steps):
			stats["bad"] = int(stats["bad"]) + 1
		seen.append(f)
		if values and _scroll_parent(f) != null:
			await _try_values(f, where, stats, steps % 2 == 1)
			if _focus() != f:  # (a value step left the focus elsewhere: put the walk back)
				f.grab_focus()
				await _frames(2)
		await _press("keys" if steps % 3 != 2 else "pad", "down")
		steps += 1
		var g: Control = _focus()
		if g == start:
			back = true
			break
		if not _focus_ok(g, sp):
			_check(false, "%s: Down x%d puts the focus on %s (hidden, disabled or outside Settings)" % [where, steps, _nm(g)])
			return seen
		if g in seen:
			_check(false, "%s: Down x%d loops back to %s without coming round to %s" % [where, steps, _nm(g), _nm(start)])
			return seen
		f = g
	_check(back, "%s: Down walks %d stops and comes back round to the start (%s)" % [where, seen.size(), _nm(start)])
	# Every row of the list visited.
	var missed: Array[String] = []
	if scroll != null:
		var content: Control = _scroll_content(scroll)
		for y: float in bands:
			var hit: bool = false
			for c: Control in seen:
				if scroll.is_ancestor_of(c) and absf(_y_in(c, content) - y) < 8.0:
					hit = true
					break
			if not hit:
				missed.append("row at y %d" % roundi(y))
	var bad: int = int(stats["bad"])
	_check(missed.is_empty(), "%s: %d stops, all %d rows of the list reached%s" % [where, seen.size(), bands.size(),
		", the focus always inside the scroll area and the screen" if bad == 0 else " (%d stops not fully shown, above)" % bad] if missed.is_empty() else \
		"%s: Down never reaches the list's %s" % [where, ", ".join(missed)])
	if values:
		var sk: Array = stats["skipped"]
		print("%s %s: Left / Right changed and restored %d sliders and %d cyclers%s" % [TAG, where, int(stats["sliders"]), int(stats["cyclers"]), (" (left alone: %s)" % ", ".join(PackedStringArray(sk))) if not sk.is_empty() else ""])
	return seen


## The focused control fully inside the screen and its scroll area (follow-focus may take a few frames).
func _in_bounds(f: Control, where: String, step: int) -> bool:
	var sc: ScrollContainer = _scroll_parent(f)
	var ok: Callable = func() -> bool:
		var fr: Rect2 = UIAudit.rect_of(f)
		if not _view().grow(TOL).encloses(fr):
			return false
		return sc == null or UIAudit.rect_of(sc).grow(TOL).encloses(fr)
	if await _until(ok, 0.5):
		return true
	var r: Rect2 = UIAudit.rect_of(f)
	var scrolled: String = ""
	if sc != null:
		var bar: ScrollBar = sc.get_v_scroll_bar()
		scrolled = ", scrolled %d of %d" % [sc.scroll_vertical, roundi(bar.max_value - bar.page)]
	_check(false, "%s: stop %d, %s (row \"%s\") at %s is not fully %s (area %s, screen %s%s)" % [where, step, _nm(f), _row_name(f), _r(r),
		"inside the screen" if not _view().grow(TOL).encloses(r) else "inside the scroll area", _r(UIAudit.rect_of(sc)) if sc else "-", _r(_view()), scrolled])
	return false


## Left / Right on a list row: a slider's value moves and comes back; a cycler's text changes and
## comes back; a row with two controls (bindings) moves the focus across and back.
func _try_values(f: Control, where: String, stats: Dictionary, pad: bool) -> void:
	var via: String = "pad" if pad else "keys"
	if f is Range:
		var s: Range = f
		var v0: float = s.value
		var up: bool = v0 < s.max_value - s.step * 0.5
		await _press(via, "right" if up else "left")
		var v1: float = s.value
		await _press(via, "left" if up else "right")
		var v2: float = s.value
		var name_: String = _row_name(f)
		_check(not is_equal_approx(v1, v0), "%s: %s on the slider \"%s\" changes its value (%s -> %s)" % [where, "Right" if up else "Left", name_, _num(v0), _num(v1)])
		_check(absf(v2 - v0) < maxf(s.step * 0.01, 0.0001), "%s: and %s puts \"%s\" back (%s, was %s)" % [where, "Left" if up else "Right", name_, _num(v2), _num(v0)])
		if absf(v2 - v0) >= maxf(s.step * 0.01, 0.0001):
			s.value = v0
		stats["sliders"] = int(stats["sliders"]) + 1
		return
	if not (f is Button) or (f as Button).toggle_mode:
		return
	var b: Button = f
	var skip: String = _risky(b.text)
	if skip != "":
		(stats["skipped"] as Array).append("\"%s\" (%s)" % [_row_name(b), skip])
		return
	var t0: String = b.text
	await _press(via, "right")
	if _focus() != b:
		var g: Control = _focus()
		var content: Control = _scroll_content(_scroll_parent(b))
		if _focus_ok(g, null) and absf(_y_in(g, content) - _y_in(b, content)) < 8.0:  # a row of two controls (a binding): Left comes back
			await _press(via, "left")
			_check(_focus() == b, "%s: Right then Left on \"%s\" comes back to it (went to %s, now %s)" % [where, _row_name(b), _nm(g), _nm(_focus())])
		else:  # (an odd hop to another row: told, not failed; the walk goes on from the row it was on)
			print("%s note: %s: Right on \"%s\" (%s) moves the focus to another row: %s" % [TAG, where, _row_name(b), _nm(b), _nm(g)])
		return
	if b.text == t0:
		if _looks_cycler(t0):
			_check(false, "%s: Right on the cycler \"%s\" changes it (stays \"%s\")" % [where, _row_name(b), t0])
		return
	var t1: String = b.text
	await _press(via, "left")
	_check(b.text == t0 and _focus() == b, "%s: Right on the cycler \"%s\" changes it (\"%s\" -> \"%s\") and Left puts it back (\"%s\")" % [where, _row_name(b), t0.strip_edges(), t1.strip_edges(), b.text.strip_edges()])
	stats["cyclers"] = int(stats["cyclers"]) + 1


## Rows the walk must not cycle: the language (rebuilds the whole panel) and the renderer (writes
## user://renderer_override.cfg, which every Godot run on the machine reads at start).
func _risky(text: String) -> String:
	for l: Array in Settings.LANGUAGES:
		if text.contains(str(l[1])):
			return "language"
	if text.contains(tr("System default")):
		return "language"
	if text.contains(tr("Standard (Forward+)")) or text.contains(tr("Light (Mobile)")):
		return "renderer"
	return ""


static func _looks_cycler(text: String) -> bool:
	return text.contains("‹") or text.contains("›") or (text.strip_edges().begins_with("<") and text.strip_edges().ends_with(">"))


func _sp_open(sp: SettingsPanel) -> bool:
	return sp.is_open and sp.is_visible_in_tree()


## The tab buttons shown (toggle buttons of one group), left to right.
func _tabs(sp: SettingsPanel) -> Array[Button]:
	var out: Array[Button] = []
	for n: Node in sp.find_children("*", "Button", true, false):
		var b: Button = n
		if b.toggle_mode and b.button_group != null and b.is_visible_in_tree():
			out.append(b)
	out.sort_custom(func(a: Button, b: Button) -> bool: return UIAudit.rect_of(a).position.x < UIAudit.rect_of(b).position.x)
	return out


func _tab_index(tabs: Array[Button]) -> int:
	for i: int in tabs.size():
		if tabs[i].button_pressed:
			return i
	return -1


func _tab_name(b: Button) -> String:
	return b.text.strip_edges().capitalize() if b != null else "?"


func _more_button(sp: SettingsPanel) -> Button:
	var want: String = tr("More settings").to_lower()
	for n: Node in sp.find_children("*", "Button", true, false):
		var b: Button = n
		if b.is_visible_in_tree() and b.text.to_lower().contains(want):
			return b
	return null


## The scroll area that holds the page's rows.
func _scroll_of_page(sp: SettingsPanel) -> ScrollContainer:
	for n: Node in sp.find_children("*", "ScrollContainer", true, false):
		if (n as Control).is_visible_in_tree():
			return n as ScrollContainer
	return null


func _scroll_content(sc: ScrollContainer) -> Control:
	for c: Node in sc.get_children():
		if c is Control and not c is ScrollBar:
			return c as Control
	return sc


## The rows of the list: the centre heights (in the scrolled content) of its shown focusable
## controls, merged where they share a row.
func _row_bands(sc: ScrollContainer) -> Array[float]:
	var out: Array[float] = []
	if sc == null:
		return out
	var content: Control = _scroll_content(sc)
	var ys: Array[float] = []
	for c: Control in UIAudit.focusables([content]):
		if c.is_visible_in_tree() and not (c is BaseButton and (c as BaseButton).disabled):
			ys.append(_y_in(c, content))
	ys.sort()
	for y: float in ys:
		if out.is_empty() or y - out[-1] > 8.0:
			out.append(y)
	return out


func _y_in(c: Control, content: Control) -> float:
	return UIAudit.rect_of(c).get_center().y - UIAudit.rect_of(content).position.y


## A short text that says which list row this is (the first label of its row), for messages.
## The row: the largest box round the control that holds no other row's controls.
func _row_name(c: Control) -> String:
	var row: Node = c
	while row.get_parent() is Control and not row.get_parent() is ScrollContainer and UIAudit.focusables([row.get_parent()]).size() <= 2:
		row = row.get_parent()
	for l: Node in row.find_children("*", "Label", true, false):
		if (l as Label).text.strip_edges() != "":
			return (l as Label).text.strip_edges().left(28)
	return _nm(c)


## Texts of the first rows shown (to see that a tab switch shows another page).
func _page_sig(sp: SettingsPanel) -> String:
	var sc: ScrollContainer = _scroll_of_page(sp)
	var out: PackedStringArray = []
	var root: Node = sp
	if sc != null:
		root = sc
	for c: Control in UIAudit.content_of([root]):
		if c is Label and out.size() < 8:
			out.append((c as Label).text)
	return "|".join(out)


func _find_settings(root: Node) -> SettingsPanel:
	return _find_class(root, "SettingsPanel") as SettingsPanel


static func _find_class(root: Node, cls: String) -> Node:
	if root == null:
		return null
	for n: Node in root.find_children("*", "", true, false):
		var s: Script = n.get_script()
		while s != null:
			if s.get_global_name() == cls:
				return n
			s = s.get_base_script()
	return null


# --- Menu walks --------------------------------------------------------------------------

## Down `items.size()` times then Up as many: each press moves to the next shown item in screen
## order, wrapping at the ends, and the focus never lands on a hidden or disabled control.
func _walk_items(items: Array[Control], via: String, where: String) -> void:
	var order: Array[Control] = items.duplicate()
	order.sort_custom(func(a: Control, b: Control) -> bool: return UIAudit.rect_of(a).get_center().y < UIAudit.rect_of(b).get_center().y)
	var n: int = order.size()
	var label: String = {"keys": "Down / Up keys", "pad": "d-pad", "stick": "left stick"}[via]
	var start: Control = _focus()
	var k0: int = order.find(start)
	if k0 < 0:
		_check(false, "%s %s: the walk starts on a menu item (focus on %s)" % [where, label, _nm(start)])
		return
	for dir: String in ["down", "up"]:
		var k: int = k0
		var ok: bool = true
		var visited: Dictionary = {}
		for i: int in n:
			await _press(via, dir)
			k = wrapi(k + (1 if dir == "down" else -1), 0, n)
			var f: Control = _focus()
			if not _focus_ok(f, null) or f != order[k]:
				_check(false, "%s %s: %s x%d goes to %s, not %s (%s)" % [where, label, dir.capitalize(), i + 1, _nm(f), _nm(order[k]), "hidden or disabled" if not _focus_ok(f, null) else "out of order"])
				ok = false
				if _focus_ok(f, null) and f in order:
					k = order.find(f)
				else:
					order[k0].grab_focus()
					await _frames(2)
					k = k0
				continue
			visited[f] = true
		_check(ok and visited.size() == n and _focus() == start, "%s %s: %s visits all %d items in order and wraps back to %s" % [where, label, dir.capitalize(), n, _nm(start)])


## Presses Down until `target` has the focus (fails after a full round).
func _focus_to(target: Control, items: Array[Control], where: String) -> void:
	for i: int in maxi(items.size() + 2, MAX_STEPS):
		if _focus() == target:
			return
		await _press("keys", "down")
	_check(_focus() == target, "%s: Down reaches %s (focus on %s)" % [where, _nm(target), _nm(_focus())])


## The item whose text is this word (translated) or whose name says it.
func _item_named(items: Array[Control], word: String) -> Control:
	var t: String = tr(word).to_lower()
	for c: Control in items:
		var txt: String = (c as Button).text.strip_edges().to_lower() if c is Button else ""
		if txt == t or txt.begins_with(t + " ") or str(c.name).to_lower().contains(word.to_lower()):
			return c
	return null


## Shown, enabled, focusable buttons under `root` (not in a closed Settings), in tree order.
func _buttons_under(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	for n: Node in root.find_children("*", "BaseButton", true, false):
		var b: BaseButton = n
		if b.is_visible_in_tree() and b.focus_mode != Control.FOCUS_NONE and not b.disabled and _alpha(b) > 0.05:
			out.append(b)
	return out


## A focus that a player can see: on a shown, enabled control (under `root` if given).
func _focus_ok(f: Control, root: Node) -> bool:
	if f == null or not is_instance_valid(f) or not f.is_visible_in_tree() or _alpha(f) <= 0.05:
		return false
	if f is BaseButton and (f as BaseButton).disabled:
		return false
	return root == null or root.is_ancestor_of(f)


# --- Layout --------------------------------------------------------------------------------

## At every size and interface scale: the menu (and in game the pause menu, opened with Esc), then
## Settings opened from its item: Basics, then every tab. Every shown Button / Label / slider lies
## inside the screen; no two shown buttons overlap.
func _layout_pass(where: String, roots: Array, items: Array[Control], set_item: Control, sp: SettingsPanel, pm: PauseMenu = null) -> void:
	var root: Window = get_tree().root
	var size0: Vector2i = root.size
	var scale0: float = Settings.ui_scale
	for sz: Vector2i in SIZES:
		for sc: float in SCALES:
			root.size = sz
			Settings.ui_scale = sc
			Settings.apply_ui_scale()
			await _frames(4)
			await _wait(0.2)
			var cfg: String = "%dx%d@%.1f" % [sz.x, sz.y, sc]
			if pm != null:
				await _press("keys", "back")
				await _until(func() -> bool: return _pm_open(pm), 1.5)
				await _settle()
				if not _pm_open(pm):
					_check(false, "pause %s: Esc opens the pause menu" % cfg)
					continue
				items = _buttons_under(pm)
				set_item = _item_named(items, "Settings")
				if set_item == null and pm.get("_settings_btn") is Control:
					set_item = pm.get("_settings_btn")
			_layout_check("%s %s" % [where, cfg], roots)
			if set_item != null and sp != null:
				await _focus_to(set_item, items, "%s %s" % [where, cfg])
				await _press("keys", "accept")
				await _until(func() -> bool: return _sp_open(sp), 1.5)
				await _settle()
				if _sp_open(sp):
					await _layout_settings(sp, "%s settings %s" % [where, cfg])
					await _press("keys", "back")
					await _until(func() -> bool: return not _sp_open(sp), 1.5)
					await _settle()
				else:
					_check(false, "%s %s: Enter on Settings opens it" % [where, cfg])
			if pm != null:
				await _press("keys", "back")
				await _until(func() -> bool: return not _pm_open(pm), 1.5)
				await _wait(0.2)
				if _pm_open(pm):
					_check(false, "pause %s: Esc closes the pause menu" % cfg)
					pm.close_menu()
	root.size = size0
	Settings.ui_scale = scale0
	Settings.apply_ui_scale()
	await _frames(3)


## Settings at one size: Basics alone (as it opens), then every tab via "More settings" and E,
## then back to Basics (Q) so it opens on Basics alone next time. The first time a screen size
## (in interface units) comes up, every view's rows are walked with Down there too.
func _layout_settings(sp: SettingsPanel, cfg: String) -> void:
	var canvas: Vector2i = Vector2i(_view().size.round())
	var walk_rows: bool = not _walked.has(canvas)
	_walked[canvas] = true
	var tabs: Array[Button] = _tabs(sp)
	if tabs.size() <= 1:
		_layout_check(cfg + " Basics", [sp])
		if walk_rows:
			await _rows_walk(sp, cfg + " Basics", false)
		var more: Button = _more_button(sp)
		if more == null:
			_check(false, "%s: Basics has a \"More settings\" button" % cfg)
			return
		await _focus_to(more, [], cfg)
		await _press("keys", "accept")
		await _until(func() -> bool: return _tabs(sp).size() >= 2, 1.0)
		await _settle()
		tabs = _tabs(sp)
	var n: int = tabs.size()
	for i: int in n:
		var k: int = _tab_index(_tabs(sp))
		var tab: String = "%s %s" % [cfg, _tab_name(_tabs(sp)[k]) if k >= 0 else "?"]
		_layout_check(tab, [sp])
		if walk_rows:
			await _rows_walk(sp, tab, false)
		await _press("keys", "next")
		await _settle()
	for i: int in n:
		if _tab_index(_tabs(sp)) <= 0:
			break
		await _press("keys", "prev")
		await _settle()


## Every shown Button / Label / slider under `roots` inside the screen (the part a scroll area
## shows), and no two shown buttons overlapping.
func _layout_check(cfg: String, roots: Array) -> void:
	var view: Rect2 = _view()
	var out: Array[String] = []
	var btns: Array[Control] = []
	var rects: Array[Rect2] = []
	var count: int = 0
	for c: Control in UIAudit.content_of(roots):
		if not (c is BaseButton or c is Label or c is RichTextLabel or c is Range):
			continue
		var r: Rect2 = UIAudit.clip_rect(c, UIAudit.rect_of(c))
		if r.size.x <= 0.5 or r.size.y <= 0.5:
			continue  # scrolled out of sight
		count += 1
		if not view.grow(TOL).encloses(r):
			out.append("%s \"%s\" at %s is off the screen %s" % [UIAudit.short_path(c), UIAudit.text_of(c).left(24).replace("\n", " "), _r(r), _r(view)])
		if c is BaseButton:
			btns.append(c)
			rects.append(r)
	for i: int in btns.size():
		for j: int in range(i + 1, btns.size()):
			if btns[i].is_ancestor_of(btns[j]) or btns[j].is_ancestor_of(btns[i]):
				continue
			var x: Rect2 = rects[i].intersection(rects[j])
			if minf(x.size.x, x.size.y) >= OVERLAP_MIN:
				out.append("%s \"%s\" and %s \"%s\" overlap by %dx%d" % [UIAudit.short_path(btns[i]), UIAudit.text_of(btns[i]).left(20), UIAudit.short_path(btns[j]), UIAudit.text_of(btns[j]).left(20), roundi(x.size.x), roundi(x.size.y)])
	for k: int in range(1, mini(out.size(), 8)):
		print("%s   also %s: %s" % [TAG, cfg, out[k]])
	if out.size() > 8:
		print("%s   also %s: ... and %d more" % [TAG, cfg, out.size() - 8])
	if out.is_empty():
		_check(count > 0, "layout %s: %d texts / buttons inside the screen (%dx%d), %d buttons, none overlapping" % [cfg, count, roundi(view.size.x), roundi(view.size.y), btns.size()])
	else:
		_check(false, "layout %s: %s%s" % [cfg, out[0], (" (and %d more)" % (out.size() - 1)) if out.size() > 1 else ""])


# --- Input ---------------------------------------------------------------------------------

## One press and release: "keys" (keyboard), "pad" (controller buttons) or "stick" (left stick).
func _press(via: String, what: String) -> void:
	if via == "stick" and what in ["up", "down", "left", "right"]:
		var m := InputEventJoypadMotion.new()
		m.device = 0
		m.axis = JOY_AXIS_LEFT_Y if what in ["up", "down"] else JOY_AXIS_LEFT_X
		m.axis_value = -1.0 if what in ["up", "left"] else 1.0
		_send(m)
		await _frames(2)
		var r := InputEventJoypadMotion.new()
		r.device = 0
		r.axis = m.axis
		r.axis_value = 0.0
		_send(r)
		await _frames(2)
		return
	if via == "keys":
		var k := InputEventKey.new()
		k.keycode = KEYS[what]
		k.physical_keycode = KEYS[what]
		k.pressed = true
		_send(k)
		await _frames(2)
		var ku: InputEventKey = k.duplicate()
		ku.pressed = false
		_send(ku)
	else:
		var b := InputEventJoypadButton.new()
		b.device = 0
		b.button_index = PAD[what]
		b.pressed = true
		_send(b)
		await _frames(2)
		var bu: InputEventJoypadButton = b.duplicate()
		bu.pressed = false
		_send(bu)
	await _frames(2)


func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## A real click: the mouse moves onto the control, the left button goes down and up.
func _click(c: Control) -> void:
	if c == null:
		return
	await _frames(2)
	var at: Vector2 = get_tree().root.get_final_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	_send(mv)
	await _frames(2)
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		_send(ev)
		await _frames(2)


# --- Small helpers -------------------------------------------------------------------------

func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func _view() -> Rect2:
	return get_viewport().get_visible_rect()


## Opacity of a control with its parents' (a menu fading in or out).
static func _alpha(c: CanvasItem) -> float:
	var a: float = c.self_modulate.a
	var n: Node = c
	while n != null:
		if n is CanvasItem:
			a *= (n as CanvasItem).modulate.a
		elif n is CanvasLayer and not (n as CanvasLayer).visible:
			return 0.0
		n = n.get_parent()
	return a


func _scroll_parent(c: Control) -> ScrollContainer:
	var p: Node = c.get_parent()
	while p is Control:
		if p is ScrollContainer:
			return p
		p = p.get_parent()
	return null


## Lets an opening or closing fade and a deferred focus finish.
func _settle() -> void:
	await _frames(3)
	await _wait(0.3)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


## Waits (frame by frame, up to `max_s` seconds) for `cond` to hold; returns whether it did.
func _until(cond: Callable, max_s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(max_s * 1000.0):
		if bool(cond.call()):
			return true
		await get_tree().process_frame
	return bool(cond.call())


func _nm(c: Node) -> String:
	if c == null or not is_instance_valid(c):
		return "nothing"
	var t: String = UIAudit.text_of(c as Control).strip_edges().replace("\n", " ").left(24) if c is Control else ""
	var nm: String = str(c.name)
	if nm.begins_with("@"):
		nm = c.get_class()
	return "%s \"%s\"" % [nm, t] if t != "" else nm


func _names(items: Array[Control]) -> String:
	return "[" + ", ".join(PackedStringArray(items.map(func(c: Control) -> String: return _nm(c)))) + "]"


static func _r(r: Rect2) -> String:
	return "%d,%d %dx%d" % [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)]


static func _num(v: float) -> String:
	return ("%.4f" % v).rstrip("0").rstrip(".")


func _check(ok: bool, what: String) -> void:
	if ok:
		_passes += 1
	else:
		_fails.append(what)
	print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])

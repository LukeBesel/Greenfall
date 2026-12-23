extends SceneTree
## Every row of the settings screen, one at a time, across real restarts (tools/check_settings_restart.sh).
## Each start checks that everything the start before it left is still there, then changes row N of the
## real panel (a click, a slider step, or a key / button pressed into a binding slot) and quits.
##   godot --headless --path . -s tools/settings_restart.gd -- --row=N
## Prints `[settings-restart] ...`; exit 0 = fine and more rows follow, 9 = fine and that was the last, 1 = lost.

const SEEN := "user://settings_restart.json"
const KEYS: Array[Key] = [KEY_F6, KEY_F7, KEY_F8, KEY_F10, KEY_F11, KEY_KP_0, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_7,
	KEY_KP_8, KEY_KP_9, KEY_INSERT, KEY_HOME, KEY_END, KEY_PAGEUP, KEY_PAGEDOWN, KEY_PAUSE, KEY_SCROLLLOCK, KEY_NUMLOCK, KEY_KP_ADD, KEY_KP_SUBTRACT,
	KEY_KP_MULTIPLY, KEY_KP_DIVIDE, KEY_KP_PERIOD, KEY_F13, KEY_F14, KEY_F15, KEY_F16, KEY_F17, KEY_F18, KEY_F19, KEY_F20]
var _s: Node


func _initialize() -> void:
	_go.call_deferred()
	create_timer(60.0).timeout.connect(quit.bind(1))


func _say(t: String) -> void:
	print("[settings-restart] ", t)


## All stored settings and every binding as they are in this process.
func _state() -> Dictionary:
	var out := {}
	for p: Dictionary in _s.get_property_list():
		var nm := str(p["name"])
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not nm.begins_with("_") and nm not in ["settings_path", "last_input_pad", "last_pad_device", "no_write", "locale_override"] \
				and typeof(_s.get(nm)) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING]:
			out[nm] = str(_s.get(nm))
	for a: Array in _s.REBINDABLE:
		out["key " + str(a[0])] = str(InputMap.action_get_events(a[0]).map(func(e: InputEvent) -> Dictionary: return _s.event_to_dict(e)))
	out["renderer"] = str(_s.call("renderer_override"))
	out["shown language"] = TranslationServer.get_locale()
	return out


func _row_name(c: Control) -> String:
	var row: Node = c
	while row and not row is PanelContainer:
		row = row.get_parent()
	for l: Node in row.find_children("*", "Label", true, false) if row else []:
		return (l as Label).text
	return "?"


## Every control that changes something, [page, control, action or "", 0 key / 1 controller]: pages in
## order, the language rows last.
func _controls(panel: Control) -> Array:
	var slots := {}
	var binds: Dictionary = panel.get("_bind_buttons")
	for a: String in binds:
		for k: int in 2:
			slots[(binds[a][k] as Node).get_instance_id()] = [a, k]
	var out: Array = []
	var last: Array = []
	var pages: Array = panel.get("_pages")
	for t: int in pages.size():
		for c: Node in (pages[t] as Node).find_children("*", "Control", true, false):
			if slots.has(c.get_instance_id()):
				out.append([t, c] + (slots[c.get_instance_id()] as Array))
			elif c.has_meta("row_ctl") and (c is Slider or c is Button) and _row_name(c) not in [root.tr("Everything else"), root.tr("Bindings")]:
				(last if _row_name(c) == root.tr("Language") else out).append([t, c, "", 0])
	return out + last


func _go() -> void:
	_s = root.get_node("Settings")
	await create_timer(0.3).timeout
	var row := 0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--row="):
			row = int(a.get_slice("=", 1))
	var now := _state()
	if row > 0:
		var was: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SEEN))
		var lost: Array[String] = []
		for k: String in was:
			if str(was[k]) != str(now.get(k)):
				lost.append("%s: %s -> %s" % [k, was[k], now.get(k)])
		if not lost.is_empty():
			_say("FAIL after row %d: %s" % [row - 1, "; ".join(lost)])
			quit(1)
			return
	var panel: Control = (load("res://ui/settings_panel.gd") as GDScript).new()
	root.add_child(panel)
	panel.call("open_panel")
	await create_timer(0.1).timeout
	var ctls := _controls(panel)
	if row >= ctls.size():
		_say("PASS %d rows, each kept by a restart" % row)
		quit(9)
		return
	var it: Array = ctls[row]
	panel.call("select_tab", it[0])
	await create_timer(0.1).timeout
	it = _controls(panel)[row]  # showing a page builds it again
	var c: Control = it[1]
	var nm := _row_name(c)
	if it[2] != "":
		(c as Button).pressed.emit()
		await create_timer(0.3).timeout
		var e: InputEvent
		if it[3] == 1:
			e = InputEventJoypadButton.new()
			(e as InputEventJoypadButton).button_index = (JOY_BUTTON_MISC1 + row % 6) as JoyButton
		else:
			e = InputEventKey.new()
			(e as InputEventKey).physical_keycode = KEYS[row % KEYS.size()]
		e.set("pressed", true)
		Input.parse_input_event(e)
		nm += " (controller)" if it[3] == 1 else " (key)"
	elif c is Slider:
		var sl := c as Slider
		sl.value += sl.step if sl.value + sl.step <= sl.max_value else -sl.step
	elif (c as Button).toggle_mode:
		(c as Button).button_pressed = not (c as Button).button_pressed
	else:
		(c as Button).pressed.emit()
	await create_timer(0.7).timeout
	var after := _state()
	var changed: Array[String] = []
	for k: String in after:
		if after[k] != now[k]:
			changed.append("%s: %s -> %s" % [k, now[k], after[k]])
	if changed.is_empty():
		_say("FAIL row %d %s: the panel changed nothing" % [row, nm])
		quit(1)
		return
	var f := FileAccess.open(SEEN, FileAccess.WRITE)
	f.store_string(JSON.stringify(after))
	f.close()
	_say("row %d %s | %s" % [row, nm, "; ".join(changed).left(200)])
	quit(0)

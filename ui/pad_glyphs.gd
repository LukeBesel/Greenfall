class_name PadGlyphs
extends RefCounted
## [deck] Controller button names and badge specs per pad family (Xbox, PlayStation, Steam
## Deck, Nintendo Switch, generic). The family follows Settings.glyph_style, or on Automatic the
## last-used controller (its USB vendor, else its name). Keyboard and mouse bindings fall back to
## Settings.event_label for names; their badges are keycaps, and mouse buttons a small mouse.
## [prompts] Face buttons are positional in Godot (JOY_BUTTON_A is the bottom one), so a Switch
## pad's bottom button reads "B" and a generic pad draws a four-dot diamond with that dot lit.

enum Style { AUTO, XBOX, PLAYSTATION, DECK, SWITCH, GENERIC }
# l10n:begin
const STYLE_NAMES: Array[String] = ["Automatic", "Xbox", "PlayStation", "Steam Deck", "Nintendo Switch", "Generic"]
# l10n:end

## button -> [Xbox, PlayStation, Deck, Switch, generic] names.
const BUTTONS: Dictionary = {
	JOY_BUTTON_A: ["A", "Cross", "A", "B", "A"], JOY_BUTTON_B: ["B", "Circle", "B", "A", "B"],
	JOY_BUTTON_X: ["X", "Square", "X", "Y", "X"], JOY_BUTTON_Y: ["Y", "Triangle", "Y", "X", "Y"],
	JOY_BUTTON_LEFT_SHOULDER: ["LB", "L1", "L1", "L", "L1"], JOY_BUTTON_RIGHT_SHOULDER: ["RB", "R1", "R1", "R", "R1"],
	JOY_BUTTON_LEFT_STICK: ["LS", "L3", "L3", "LS", "L3"], JOY_BUTTON_RIGHT_STICK: ["RS", "R3", "R3", "RS", "R3"],
	JOY_BUTTON_BACK: ["View", "Create", "View", "−", "Select"], JOY_BUTTON_START: ["Menu", "Options", "Menu", "+", "Start"],
	JOY_BUTTON_GUIDE: ["Guide", "PS", "Steam", "Home", "Home"], JOY_BUTTON_MISC1: ["Share", "Mute", "QAM", "Capture", "Share"],
	JOY_BUTTON_DPAD_UP: ["D-pad up", "D-pad up", "D-pad up", "D-pad up", "D-pad up"],
	JOY_BUTTON_DPAD_DOWN: ["D-pad down", "D-pad down", "D-pad down", "D-pad down", "D-pad down"],
	JOY_BUTTON_DPAD_LEFT: ["D-pad left", "D-pad left", "D-pad left", "D-pad left", "D-pad left"],
	JOY_BUTTON_DPAD_RIGHT: ["D-pad right", "D-pad right", "D-pad right", "D-pad right", "D-pad right"],
	JOY_BUTTON_PADDLE1: ["P1", "P1", "R4", "P1", "P1"], JOY_BUTTON_PADDLE2: ["P2", "P2", "L4", "P2", "P2"],
	JOY_BUTTON_PADDLE3: ["P3", "P3", "R5", "P3", "P3"], JOY_BUTTON_PADDLE4: ["P4", "P4", "L5", "P4", "P4"],
	JOY_BUTTON_TOUCHPAD: ["Touchpad", "Touchpad", "Touchpad", "Touchpad", "Touchpad"],
}
const TRIGGERS: Array = [["LT", "L2", "L2", "ZL", "L2"], ["RT", "R2", "R2", "ZR", "R2"]]
const STICKS: Array = [["LS", "L stick", "L stick", "L stick", "L stick"], ["RS", "R stick", "R stick", "R stick", "R stick"]]
## Face-button colours per family (Xbox letters; PlayStation shapes; Deck, Switch and generic are
## monochrome, as printed on those pads).
const XBOX_COLORS: Dictionary = {
	JOY_BUTTON_A: Color(0.48, 0.82, 0.36), JOY_BUTTON_B: Color(0.94, 0.38, 0.33),
	JOY_BUTTON_X: Color(0.36, 0.6, 1.0), JOY_BUTTON_Y: Color(1.0, 0.82, 0.3),
}
const PS_COLORS: Dictionary = {
	JOY_BUTTON_A: Color(0.55, 0.7, 1.0), JOY_BUTTON_B: Color(1.0, 0.45, 0.45),
	JOY_BUTTON_X: Color(0.95, 0.6, 0.85), JOY_BUTTON_Y: Color(0.4, 0.88, 0.72),
}
const MONO := Color(0.92, 0.92, 0.9)
## Where each face button sits on the pad (for the generic diamond).
const FACE_DIR: Dictionary = {
	JOY_BUTTON_A: Vector2.DOWN, JOY_BUTTON_B: Vector2.RIGHT, JOY_BUTTON_X: Vector2.LEFT, JOY_BUTTON_Y: Vector2.UP,
}
## USB vendor ids that settle the family on their own.
const VENDORS: Dictionary = {0x054C: Style.PLAYSTATION, 0x057E: Style.SWITCH, 0x045E: Style.XBOX}
const PS_HINTS: Array[String] = ["ps3", "ps4", "ps5", "dualshock", "dualsense", "playstation", "sony", "wireless controller"]
const SWITCH_HINTS: Array[String] = ["nintendo", "switch", "joy-con", "joycon", "pro controller"]
const XBOX_HINTS: Array[String] = ["xbox", "x-box", "xinput", "microsoft", "steam", "logitech gamepad", "f310", "f710"]


## Pad family in use: the setting, else guessed from the last-used controller.
static func style() -> int:
	if Settings.glyph_style != Style.AUTO:
		return Settings.glyph_style
	var dev: int = Settings.last_pad_device
	var on: bool = dev in Input.get_connected_joypads()
	var vendor: int = int(Input.get_joy_info(dev).get("vendor_id", 0)) if on else 0
	return style_for(Input.get_joy_name(dev) if on else "", vendor, OS.get_environment("SteamDeck") == "1")


## Family from a controller's name and USB vendor id (0 = unknown).
static func style_for(joy_name: String, vendor: int, on_deck: bool = false) -> int:
	var n: String = joy_name.to_lower()
	if "steam deck" in n or (on_deck and ("steam" in n or n == "")):
		return Style.DECK
	if VENDORS.has(vendor):
		return int(VENDORS[vendor])
	return style_for_name(joy_name, on_deck)


static func style_for_name(joy_name: String, on_deck: bool = false) -> int:
	var n: String = joy_name.to_lower()
	for h: String in PS_HINTS:
		if h in n:
			return Style.PLAYSTATION
	if "steam deck" in n or (on_deck and ("steam" in n or n == "")):
		return Style.DECK
	for h: String in SWITCH_HINTS:
		if h in n:
			return Style.SWITCH
	for h: String in XBOX_HINTS:
		if h in n:
			return Style.XBOX
	return Style.XBOX if n.strip_edges() == "" else Style.GENERIC


static func _col(st: int) -> int:
	return clampi(st, 1, Style.size() - 1) - 1


## Short name for a binding in the given family ("A", "Cross", "R2", "ZL", "LS up", "E", "LMB").
static func event_name(ev: InputEvent, st: int = -1) -> String:
	if ev == null:
		return "—"
	if st < 0:
		st = style()
	if ev is InputEventJoypadButton:
		var b: int = (ev as InputEventJoypadButton).button_index
		if not BUTTONS.has(b):
			return TranslationServer.translate("Button %d") % b
		var nm: String = str(BUTTONS[b][_col(st)])
		return TranslationServer.translate(nm) if nm.begins_with("D-pad") or nm == "Touchpad" else nm
	if ev is InputEventJoypadMotion:
		var m: InputEventJoypadMotion = ev
		if m.axis == JOY_AXIS_TRIGGER_LEFT or m.axis == JOY_AXIS_TRIGGER_RIGHT:
			return str(TRIGGERS[0 if m.axis == JOY_AXIS_TRIGGER_LEFT else 1][_col(st)])
		var stick: String = str(STICKS[0 if m.axis <= JOY_AXIS_LEFT_Y else 1][_col(st)])
		var neg: bool = m.axis_value < 0.0
		var dir: String = ("left" if neg else "right") if m.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X] else ("up" if neg else "down")
		return "%s %s" % [stick, dir]
	return Settings.event_label(ev)


## Drawing spec for a binding: {shape, text, color, dir}. Shapes: key, mouse, face, face_pos,
## ps_cross, ps_circle, ps_square, ps_triangle, bumper, trigger, dpad, stick, menu, view, plus,
## minus. A key may carry an "arrow" dir (arrow keys); a mouse a "button" (left, right, middle,
## wheel_up, wheel_down, or "" for moving the mouse).
static func badge(ev: InputEvent, st: int = -1) -> Dictionary:
	if st < 0:
		st = style()
	var out: Dictionary = {"shape": "key", "text": Settings.event_label(ev) if ev else "—", "color": UITheme.CREAM, "dir": Vector2.ZERO}
	if ev is InputEventKey:
		var arrow: Vector2 = KeyNames.arrow_dir(ev as InputEventKey)
		if arrow != Vector2.ZERO:
			out["arrow"] = arrow
			out["text"] = ""
	elif ev is InputEventMouseButton:
		var mb: int = (ev as InputEventMouseButton).button_index
		var which: String = {MOUSE_BUTTON_LEFT: "left", MOUSE_BUTTON_RIGHT: "right", MOUSE_BUTTON_MIDDLE: "middle",
			MOUSE_BUTTON_WHEEL_UP: "wheel_up", MOUSE_BUTTON_WHEEL_DOWN: "wheel_down"}.get(mb, "")
		if which != "":
			out["shape"] = "mouse"
			out["button"] = which
			out["text"] = ""
	elif ev is InputEventJoypadButton:
		var b: int = (ev as InputEventJoypadButton).button_index
		out["text"] = event_name(ev, st)
		match b:
			JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y:
				match st:
					Style.PLAYSTATION:
						out["shape"] = {JOY_BUTTON_A: "ps_cross", JOY_BUTTON_B: "ps_circle", JOY_BUTTON_X: "ps_square", JOY_BUTTON_Y: "ps_triangle"}[b]
						out["color"] = PS_COLORS[b]
					Style.GENERIC:
						out["shape"] = "face_pos"
						out["dir"] = FACE_DIR[b]
						out["color"] = MONO
					_:
						out["shape"] = "face"
						out["color"] = XBOX_COLORS[b] if st == Style.XBOX else MONO
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
				out["shape"] = "bumper"
			JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK:
				out["shape"] = "stick"
				out["text"] = "L" if b == JOY_BUTTON_LEFT_STICK else "R"
				out["press"] = true
			JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
				out["shape"] = "dpad"
				out["dir"] = {JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT}[b]
			JOY_BUTTON_START:
				out["shape"] = {Style.PLAYSTATION: "bumper", Style.SWITCH: "plus", Style.GENERIC: "bumper"}.get(st, "menu")
			JOY_BUTTON_BACK:
				out["shape"] = {Style.PLAYSTATION: "bumper", Style.SWITCH: "minus", Style.GENERIC: "bumper"}.get(st, "view")
			_:
				out["shape"] = "bumper"
	elif ev is InputEventJoypadMotion:
		var m: InputEventJoypadMotion = ev
		if m.axis == JOY_AXIS_TRIGGER_LEFT or m.axis == JOY_AXIS_TRIGGER_RIGHT:
			out["shape"] = "trigger"
			out["text"] = event_name(ev, st)
		else:
			out["shape"] = "stick"
			out["text"] = "L" if m.axis <= JOY_AXIS_LEFT_Y else "R"
			var neg: bool = m.axis_value < 0.0
			out["dir"] = (Vector2.LEFT if neg else Vector2.RIGHT) if m.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X] else (Vector2.UP if neg else Vector2.DOWN)
	return out

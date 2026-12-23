extends Control
## The small HUD remote and the deck lid operate the same players. Never
## build a second shuffle list, and never seek or restart a one-use CD.

signal activated(step: int)
const ICE := Color("58f3ff")
const HONEY := Color("ffc06a")
const WIDTH := 132.0
const HEIGHT := 48.0
const PLACES: Array[Key] = [KEY_BRACKETLEFT, KEY_BACKSLASH, KEY_BRACKETRIGHT]

var latched := false
var scratched := false
var buttons: Array[Button] = []
## The names of the keys for back, pause and next.
var keys := ["[", "\\", "]"]
## This keyboard types none of these signs without AltGr (German, French, Spanish), which key_step() must
## leave alone: the three keys in the same places do it, under the names they have there.
var by_place := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	var printed := PLACES.map(_key_name)
	by_place = not printed.any(func(key: String) -> bool: return key in keys)
	if by_place:
		keys = printed
	for step in [-1, 0, 1]:
		var b := Button.new()
		b.flat = true
		b.size = Vector2(44, HEIGHT)
		b.position.x = (step + 1) * 44
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for style in ["normal", "focus", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		b.draw.connect(_icon.bind(b, step))
		b.pressed.connect(activate.bind(step))
		buttons.append(b)
		add_child(b)
	Settings.input_device_changed.connect(func(_pad: bool) -> void: _tips())


func sync(deck: Node, interactive: bool) -> void:
	var was := [latched, scratched]
	latched = bool(deck.listening_paused)
	scratched = deck.scratch_busy()
	var can_step := not scratched and not Tunes.adjacent(deck.current(), 1).is_empty()
	var labels := [tr("Previous track"), tr("Resume music") if latched else tr("Pause music"), tr("Next track")]
	for i in buttons.size():
		var b := buttons[i]
		b.disabled = i != 1 and not can_step
		b.focus_mode = FOCUS_ALL if interactive else FOCUS_NONE
		b.accessibility_name = labels[i]
		if was != [latched, scratched]:  # a hover, focus or disabled change draws itself
			b.queue_redraw()
	_tips()


## The keys [ \\ ] are for a keyboard: a controller presses the button it stands on.
func _tips() -> void:
	for i in buttons.size():
		buttons[i].tooltip_text = buttons[i].accessibility_name + ("" if Settings.last_input_pad else "  " + keys[i])


func key_step(event: InputEvent) -> int:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return 2
	var k := event as InputEventKey
	if k.ctrl_pressed or k.meta_pressed or k.alt_pressed or k.shift_pressed:
		return 2
	var code := k.keycode if k.keycode != KEY_NONE else k.physical_keycode
	if by_place and code not in [KEY_MEDIAPREVIOUS, KEY_MEDIAPLAY, KEY_MEDIANEXT]:
		code = k.physical_keycode
	match code:
		KEY_BRACKETLEFT, KEY_MEDIAPREVIOUS: return -1
		KEY_BACKSLASH, KEY_MEDIAPLAY: return 0
		KEY_BRACKETRIGHT, KEY_MEDIANEXT: return 1
	return 2


## (Its own function: a test puts another keyboard here.)
func _key_name(code: Key) -> String:
	return KeyNames.label(Settings._key(code))


func activate(step: int) -> bool:
	var d := Tunes.director()
	if not d or not d.on_air():
		return false
	var accepted: bool = d.toggle_listening() if step == 0 else Tunes.skip_track(step)
	if accepted:
		Audio.play("click", 1.0, -10.0)
		activated.emit(step)
	return accepted


func _icon(b: Button, step: int) -> void:
	var c := b.size * 0.5
	var hot := (b.has_focus() or b.is_hovered()) and not b.disabled
	var accent := HONEY if scratched else ICE
	var ink := accent if hot else Color.WHITE
	if b.disabled:
		ink = Color(0.85, 0.9, 0.9, 0.28)
	if step == 0:
		for i in 5:
			b.draw_circle(c, 19.0 + 1.55*i, Color(accent, 0.065 if hot else 0.035), true, -1, true)
		b.draw_circle(c, 17.0, Color("102531"), true, -1, true)
		b.draw_arc(c, 17.0, 0.0, TAU, 60, accent, 2.0, true)
		if not latched:
			for dx in [-3.0, 3.0]:
				b.draw_line(c+Vector2(dx,-6.6), c+Vector2(dx,6.6), ink, 3.2, true)
			return
	elif hot:
		b.draw_circle(c, 15.0, Color(accent, 0.17), true, -1, true)
	var dir := -1.0 if step == -1 else 1.0
	var t := c + Vector2(-dir if step else 1.0, 0)
	b.draw_colored_polygon(PackedVector2Array([t + Vector2(dir * 6, 0),
		t + Vector2(-dir * 5.5, 7), t + Vector2(-dir * 5.5, -7)]), ink)
	if step:
		var offset := c + Vector2(dir*7,0)
		b.draw_line(offset - Vector2(0,7), offset + Vector2(0,7), ink, 2.5, true)

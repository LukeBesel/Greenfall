class_name TitleSongTag
extends Control
## [tunes] The title screen's now-playing tag, bottom right (the menu sits on the left): a small
## note, "Sunbaked, Two Suns Tango Orchestra". It fades in bright for a few seconds when a song
## starts, then stays subtle.

const BRIGHT_S: float = 5.0
const SUBTLE: float = 0.8  # [v10ui] was 0.42: too faint to read

var _label: Label
var _note: Control
var _t: float = 99.0
var _id: String = ""


func _ready() -> void:
	name = "TitleSongTag"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # [qafix] QA #21: set_anchors_preset kept a 0x0 rect, so the tag sat off-screen
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# [v10ui] Critic 19: the bare text lay on the junk of the title view and could not be read.
	# It sits on a soft dark plate now, and stays readable after the first bright seconds.
	var plate := PanelContainer.new()
	var sb: StyleBoxFlat = Inst.chip(0, 0.72)
	sb.content_margin_left = 12
	sb.content_margin_right = 14
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	plate.add_theme_stylebox_override("panel", sb)
	plate.anchor_left = 1.0
	plate.anchor_right = 1.0
	plate.anchor_top = 1.0
	plate.anchor_bottom = 1.0
	plate.offset_right = -36
	plate.offset_bottom = -32
	plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(hb)
	_note = NoteIcon.new()
	hb.add_child(_note)
	_label = UITheme.label("", 15, UITheme.CREAM)
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	_label.add_theme_constant_override("shadow_offset_y", 1)
	# [qafix] QA #21: a clipped Label in a box has no minimum width, so it collapsed to 1 px. It
	# sizes to its text now (the text is shortened in _short); the box keeps it at the right edge.
	_label.clip_text = false
	hb.add_child(_label)
	modulate.a = 0.0


## How far the plate stays from the bottom of the screen: level with the version line (main_menu.gd).
func set_edge(px: float) -> void:
	(get_child(0) as Control).offset_bottom = -px


func _process(delta: float) -> void:
	if Loader.busy():  # comes in with the menu, never through the loading picture
		return
	var id: String = Tunes.now_playing()
	if id != _id:
		_id = id
		if id != "":
			_label.text = short("%s, %s" % [tr(Tunes.title(id)), tr(Tunes.artist_name(id))])
			_t = 0.0
	_t += delta
	var want: float = 0.0
	if _id != "":
		want = 1.0 if _t < BRIGHT_S else SUBTLE
	modulate.a = move_toward(modulate.a, want, delta / (0.8 if want > modulate.a else 1.6))


## [qafix] Long song + artist names end in an ellipsis instead of running off the screen.
static func short(text: String, max_chars: int = 56) -> String:
	return text if text.length() <= max_chars else text.left(max_chars - 1).strip_edges() + "…"


class NoteIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(16, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := UITheme.ICE
		draw_circle(Vector2(5.5, 17.0), 4.0, c)
		draw_line(Vector2(9.2, 17.0), Vector2(9.2, 3.0), c, 1.8, true)
		draw_line(Vector2(9.2, 3.0), Vector2(14.5, 6.5), c, 2.2, true)

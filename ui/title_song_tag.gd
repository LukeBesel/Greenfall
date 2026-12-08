class_name TitleSongTag
extends Control
## [tunes] The title screen's now-playing tag, bottom right (the menu sits on the left): a small
## note, the song's title and, quieter, its artist ("Sunbaked · Two Suns Tango Orchestra"). It fades
## in bright for a few seconds when a song starts, then stays subtle.
## [menus] Flat, like the rest of the title: a graphite plate with a hairline edge, square corners.

const BRIGHT_S: float = 5.0
const SUBTLE: float = 0.8  # [v10ui] was 0.42: too faint to read
const MAX_CHARS: int = 56

var _plate: PanelContainer
var _label: Label  # the song's title
var _by: Label  # "· artist"
var _note: Control
var _t: float = 99.0
var _id: String = ""


func _ready() -> void:
	name = "TitleSongTag"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # [qafix] QA #21: set_anchors_preset kept a 0x0 rect, so the tag sat off-screen
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# [v10ui] Critic 19: the bare text lay on the junk of the title view and could not be read.
	# It sits on a plate, and stays readable after the first bright seconds.
	_plate = PanelContainer.new()
	var sb: StyleBoxFlat = UITheme.box(Color(0.03, 0.034, 0.038, 0.72), UITheme.RUST, 1, 0, 0)
	sb.anti_aliasing = false
	sb.content_margin_left = 10
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_plate.add_theme_stylebox_override("panel", sb)
	_plate.anchor_left = 1.0
	_plate.anchor_right = 1.0
	_plate.anchor_top = 1.0
	_plate.anchor_bottom = 1.0
	_plate.offset_right = -36
	_plate.offset_bottom = -36
	_plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(hb)
	_note = NoteIcon.new()
	_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_note)
	_label = _text("medium", UITheme.CREAM)
	hb.add_child(_label)
	_by = _text("regular", Color(0.68, 0.69, 0.67))
	hb.add_child(_by)
	modulate.a = 0.0


## A plain line on the plate (no halo: the plate gives the contrast).
func _text(weight: String, ink: Color) -> Label:
	var l: Label = UITheme.label("", 14, ink)
	l.add_theme_font_override("font", UITheme.face(weight))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.add_theme_constant_override("shadow_outline_size", 0)
	# [qafix] QA #21: a clipped Label in a box has no minimum width, so it collapsed to 1 px. It
	# sizes to its text now (the text is shortened in short()); the box keeps it at the right edge.
	l.clip_text = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Where the plate's bottom-right corner sits, from the screen's bottom-right (the title lines
## its foot up with the menu's footer).
func place(right: float, bottom: float) -> void:
	if _plate == null:
		return
	if _plate.offset_right != -right:
		_plate.offset_right = -right
	if _plate.offset_bottom != -bottom:
		_plate.offset_bottom = -bottom


func plate_width() -> float:
	return _plate.get_combined_minimum_size().x if _plate else 0.0


func _process(delta: float) -> void:
	var id: String = Tunes.now_playing()
	if id != _id:
		_id = id
		if id != "":
			var parts: Array[String] = split_short(tr(Tunes.title(id)), tr(Tunes.artist_name(id)))
			_label.text = parts[0]
			_by.text = ("·  " + parts[1]) if parts[1] != "" else ""
			_by.visible = parts[1] != ""
			_t = 0.0
	_t += delta
	var want: float = 0.0
	if _id != "":
		want = 1.0 if _t < BRIGHT_S else SUBTLE
	modulate.a = move_toward(modulate.a, want, delta / (0.8 if want > modulate.a else 1.6))


## [qafix] Long song + artist names end in an ellipsis instead of running off the screen.
static func short(text: String, max_chars: int = MAX_CHARS) -> String:
	return text if text.length() <= max_chars else text.left(max_chars - 1).strip_edges() + "…"


## Title and artist within MAX_CHARS together: the artist gives way first, then the title.
static func split_short(title: String, artist: String, max_chars: int = MAX_CHARS) -> Array[String]:
	var room: int = max_chars - 3  # the "·  " between them
	if title.length() + artist.length() <= room:
		return [title, artist]
	var t: String = short(title, maxi(16, room - mini(artist.length(), 22)))
	var a: String = short(artist, maxi(0, room - t.length()))
	if a.length() < 6:  # a stub of a name says nothing: the title alone
		return [short(title, max_chars), ""]
	return [t, a]


class NoteIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(11, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Color(0.8, 0.8, 0.77)
		var y: float = size.y * 0.5 - 8.0
		draw_circle(Vector2(3.6, y + 12.6), 2.9, c)
		draw_line(Vector2(6.1, y + 12.6), Vector2(6.1, y + 1.5), c, 1.3, true)
		draw_line(Vector2(6.1, y + 1.5), Vector2(10.0, y + 4.2), c, 1.3, true)

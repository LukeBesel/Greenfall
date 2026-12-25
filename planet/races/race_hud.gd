extends CanvasLayer
## What a race shows: the clock, the gate, how far ahead of the robot Lumi is, the countdown, the result,
## and an arrow at the screen's edge while the next gate is out of sight (races.gd).

const TOP: float = 70.0        # px, under the compass and its distance: the start message and the result
const SIDE := Vector2(27.0, 128.0)  # px, the clock during a race: under the counters, so the light over the next gate shows
const GUIDE := Color(0.45, 1.0, 0.62)  # the green of the light and the arrows (race_guide.gd)
const EDGE: float = 90.0
const COUNT_PX: int = 76
const LINE_PX: int = 19        # the gate and the lead

var _root: Control
var _panel: PanelContainer
var _name: Label
var _clock: Label
var _gate: Label
var _gap: Label
var _big: Label
var _note: Label
var _note_box: PanelContainer
var _arrow: Control
var _to := Vector3.INF
var _note_t: float = 0.0
var _screen_up: bool = false
var _middle: bool = false      # the result stands in the middle, the running clock at the side


func _ready() -> void:
	layer = 6
	EventBus.ui_modal_changed.connect(func(open: bool) -> void: _screen_up = open)
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = HudReadable.theme()
	add_child(_root)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ObjectiveCard.quiet_frame(_panel)
	# Twice as thick as the other cards' plate: here the world rushes by behind it.
	_panel.draw.connect(func() -> void: ObjectiveCard.plate(_panel, Rect2(Vector2.ZERO, _panel.size), ObjectiveCard.PLATE_ALPHA))
	_root.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	_panel.add_child(vb)
	_name = _label(vb, HudReadable.PX_BODY, UITheme.CREAM)
	_clock = _label(vb, HudReadable.PX_DISPLAY, UITheme.CREAM)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	_gate = _label(row, LINE_PX, UITheme.CREAM)
	_gap = _label(row, LINE_PX, UITheme.CREAM)
	for l: Label in [_gate, _gap]:  # read at full speed, against stone arches and foam
		l.add_theme_font_override("font", UITheme.face("bold"))
		l.add_theme_constant_override("outline_size", 7)
		l.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.09, 0.95))
	_big = _label(_root, COUNT_PX, UITheme.CREAM)
	_big.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_big.offset_top = -170.0
	# Under the compass: in the middle of the picture it lay over the start board and the course.
	_note_box = PanelContainer.new()
	_note_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_note_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_note_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ObjectiveCard.quiet_frame(_note_box)
	_root.add_child(_note_box)
	_note = _label(_note_box, HudReadable.PX_TITLE + 2, UITheme.CREAM)
	for l: Label in [_big, _note]:  # over the world, with no panel behind them
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0.04, 0.07, 0.1, 0.85))
	_arrow = Control.new()
	_arrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.draw.connect(_draw_arrow)
	_root.add_child(_arrow)
	hide_all()


func _label(into: Node, px: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	into.add_child(l)
	return l


func _process(delta: float) -> void:
	_root.visible = not _screen_up
	_panel.scale = Vector2.ONE * Settings.hud_factor()
	_panel.position = Vector2((_root.size.x - _panel.size.x * _panel.scale.x) * 0.5, TOP) if _middle else SIDE * _panel.scale.x
	_note_t = maxf(0.0, _note_t - delta)
	_note_box.visible = _note_t > 0.0
	if _note_box.visible:
		_note_box.modulate.a = clampf(_note_t * 2.0, 0.0, 1.0)
		_note_box.scale = _panel.scale
		_note_box.pivot_offset = Vector2(_note_box.size.x * 0.5, 0.0)
		_note_box.position.y = TOP
	if _arrow.visible:
		_arrow.queue_redraw()


func hide_all() -> void:
	_panel.visible = false
	_big.text = ""
	_note.text = ""
	_note_t = 0.0
	_arrow.visible = false


func open(title: String) -> void:
	_middle = false
	_panel.reset_size()
	_panel.visible = true
	_name.text = title
	_gap.text = ""


static func clock_text(s: float) -> String:
	return "%d:%04.1f" % [int(s / 60.0), fmod(floorf(s * 10.0) / 10.0, 60.0)]


## `gap`: seconds ahead of the robot, below 0 behind it.
func show_run(t: float, gate: int, gates: int, gap: float, rival: String) -> void:
	_clock.text = clock_text(t)
	_gate.text = tr("Gate %d / %d") % [gate, gates] if gate <= gates else tr("To the finish")
	_gap.text = (tr("%.1f s ahead of %s") if gap >= 0.0 else tr("%.1f s behind %s")) % [absf(gap), rival]
	_gap.add_theme_color_override("font_color", UITheme.GREEN if gap >= 0.0 else UITheme.GOLD)


func show_flags(found: int, of: int, left: float) -> void:
	_clock.text = clock_text(maxf(left, 0.0))
	_gate.text = tr("Flags %d / %d") % [found, of]
	_gap.text = ""


func result(t: float, words: String, more: String = "") -> void:
	_middle = true
	_note_t = 0.0
	_panel.reset_size()
	_clock.text = clock_text(t)
	_gate.text = words
	_gap.text = more
	_gap.add_theme_color_override("font_color", UITheme.GREEN)
	_big.text = ""
	_arrow.visible = false


func count(text: String) -> void:
	_big.text = text


func note(text: String, seconds: float = 2.0) -> void:
	_note.text = text
	_note_t = seconds
	_note_box.reset_size()
	_note_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE)


func point_to(at: Vector3) -> void:
	_to = at
	_arrow.visible = at != Vector3.INF


func _draw_arrow() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or _to == Vector3.INF:
		return
	var size: Vector2 = _arrow.size
	var mid: Vector2 = size * 0.5
	var p: Vector2 = cam.unproject_position(_to)
	var behind: bool = cam.is_position_behind(_to)
	if not behind and Rect2(Vector2.ZERO, size).grow(-30.0).has_point(p):
		return
	var v: Vector3 = cam.global_basis.inverse() * (_to - cam.global_position)
	var on := Vector2(v.x, -v.y if not behind else maxf(absf(v.x) * 0.25, 1.0)).normalized()
	var half: Vector2 = mid - Vector2(EDGE, EDGE + 60.0)
	var at: Vector2 = mid + on * minf(half.x / maxf(absf(on.x), 0.001), half.y / maxf(absf(on.y), 0.001))
	var side: Vector2 = on.orthogonal()
	var pts := PackedVector2Array([at + on * 34.0, at - on * 17.0 + side * 26.0, at - on * 5.0, at - on * 17.0 - side * 26.0])
	var edge := PackedVector2Array([at + on * 41.0, at - on * 24.0 + side * 33.0, at - on * 9.0, at - on * 24.0 - side * 33.0])
	_arrow.draw_colored_polygon(edge, Color(0.02, 0.06, 0.09, 0.7))
	_arrow.draw_colored_polygon(pts, GUIDE)

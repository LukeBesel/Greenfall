class_name StormSign
extends CanvasLayer
## "Strong winds": a small sign under the compass shortly before a storm and in its first seconds
## (WindStorm). The three streaks lean the way the wind blows on the screen.

const TOP: float = 74.0
const FADE_S: float = 0.6

var storm: WindStorm
var _panel: PanelContainer
var _mark: Control
var _up: bool = false
var _screen: bool = false


func _ready() -> void:
	layer = 5
	EventBus.ui_modal_changed.connect(func(open: bool) -> void: _screen = open)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = HudReadable.theme()
	add_child(root)
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.offset_top = TOP
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ObjectiveCard.quiet_frame(_panel)
	root.add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_panel.add_child(row)
	_mark = Control.new()
	_mark.custom_minimum_size = Vector2(30, 26)
	_mark.draw.connect(_draw_mark)
	row.add_child(_mark)
	var words := Label.new()
	words.text = tr("Strong winds")
	words.add_theme_font_size_override("font_size", HudReadable.PX_BODY)
	words.add_theme_color_override("font_color", UITheme.GOLD)
	row.add_child(words)
	_panel.modulate.a = 0.0
	visible = false


func show_it(on: bool, delta: float) -> void:
	var hud: Variant = storm.world.get("hud") if is_instance_valid(storm.world) else null
	var may: bool = on and not _screen and not Races.running(storm.world) and (not hud is CanvasLayer or (hud as CanvasLayer).visible)
	_panel.modulate.a = move_toward(_panel.modulate.a, 1.0 if may else 0.0, delta / FADE_S)
	visible = _panel.modulate.a > 0.0
	if visible:
		_panel.scale = Vector2.ONE * Settings.hud_factor()
		_panel.pivot_offset = Vector2(_panel.size.x * 0.5, 0.0)
		_mark.queue_redraw()


## Three streaks with a curl at the end; mirrored when the wind blows to the left of the screen.
func _draw_mark() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var to_left: bool = cam != null and storm.blows.dot(cam.global_basis.x) < 0.0
	var size: Vector2 = _mark.size
	var slide: float = 0.0 if Settings.reduced_motion else 1.5 * sin(Time.get_ticks_msec() * 0.004)
	for k: int in 3:
		var y: float = size.y * (0.28 + 0.24 * k)
		var pts := PackedVector2Array([Vector2(2.0 + 4.0 * (k % 2), y)])
		var end: float = size.x * [0.62, 0.8, 0.52][k] + slide * (1.0 if k % 2 == 0 else -1.0)
		pts.append(Vector2(end, y))
		var turn: float = -1.0 if k < 2 else 1.0
		for a: int in range(1, 8):
			var t: float = PI * 1.25 * a / 7.0
			pts.append(Vector2(end + 3.6 * sin(t), y + turn * 3.6 * (1.0 - cos(t))))
		if to_left:
			for i: int in pts.size():
				pts[i].x = size.x - pts[i].x
		_mark.draw_polyline(pts, UITheme.GOLD, 2.0, true)

class_name ThoughtBubble
extends CanvasLayer
## One small smoky-glass bubble beside Lumi's or Juno's head (story/banter.gd). Lumi's is a thought,
## with a trail of dots; Juno's is speech, with a tail. It stays off to that one's own side, never
## over him or the ground ahead, takes no input, and uses the player's subtitle size, backing and
## text size. Nothing is worked out while it is hidden.

const WIDTH: float = 230.0
const FADE_S: float = 0.22
const MARGIN: float = 24.0
const LUMI_HEAD_M: float = 1.35
const JUNO_HEAD_M: float = 0.16
const LINKS: Dictionary = {"lumi": Vector2(-58, -30), "juno": Vector2(36, -36)}  # head to nearest corner, px

var who: String = "lumi"
var _of: Node3D
var _glass: Glass
var _label: Label
var _name: Label  # who it is (Settings.bubble_names)
var _on: bool = false
var _fade: Tween


func _ready() -> void:
	layer = 5  # under the message bar and every screen
	_glass = Glass.new()
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass.theme = UITheme.get_theme()
	_glass.modulate.a = 0.0
	add_child(_glass)
	_label = UITheme.label("", 16, Color.WHITE)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_label.set_meta(&"a11y_text_fixed", true)  # sized here, like the message bar
	_glass.add_child(_label)
	_name = UITheme.label("", 12, Color.WHITE)
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_name.set_meta(&"a11y_text_fixed", true)
	_name.add_theme_font_override("font", UITheme.face("bold", 2))
	_glass.add_child(_name)
	visible = false
	set_process(false)


func show_line(text: String, p_who: String, of: Node3D) -> void:
	who = p_who
	_of = of
	_on = true
	_label.text = text
	_restyle()
	visible = true
	set_process(true)
	_place()
	_glass.modulate.a = 0.0
	_fade_to(1.0)


func hide_line() -> void:
	if not _on:
		return
	_on = false
	_fade_to(0.0)


func text() -> String:
	return _label.text if _on else ""


func rect() -> Rect2:
	return _glass.get_global_rect()


## The name over a bubble: Juno's as on the message bar, Lumi's as the player named him.
static func name_of(p_who: String) -> String:
	if p_who == "juno":
		return TranslationServer.translate(Subtitles.SPEAKERS["glim"]["tag"])
	return str(GameState.flags.get("patch_name", "Lumi"))


func _fade_to(a: float) -> void:
	if _fade:
		_fade.kill()
	if not is_inside_tree():
		return
	_fade = create_tween()
	_fade.tween_property(_glass, "modulate:a", a, FADE_S)
	if a <= 0.0:
		_fade.tween_callback(func() -> void:
			visible = false
			set_process(false))


func _restyle() -> void:
	var level: int = Settings.subtitle_backing
	var px: int = maxi(Settings.MIN_FONT_PX, Subtitles.font_sizes()[1] - 2)
	_label.add_theme_font_override("font", UITheme.face("medium"))
	_label.add_theme_font_size_override("font_size", px)
	_label.add_theme_color_override("font_color", Subtitles.SPEAKERS["glim"]["col"] if who == "juno" else Subtitles.SPEAKERS["wren"]["col"])
	Subtitles.style_text(_label, level)
	_glass.ink = Subtitles.backing_style(level).bg_color
	_glass.light = Subtitles.SPEAKERS["glim"]["tag_col"] if who == "juno" else Subtitles.TransmissionPanel.SIGNAL
	_glass.thought = who == "lumi"
	# As wide as the line needs, up to a narrow column that grows with the type.
	var most: float = WIDTH * px / 17.0
	var face: Font = _label.get_theme_font("font")
	var flags := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var box: Vector2 = face.get_multiline_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, most, px, -1, flags)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(ceilf(box.x) + 2.0, 0.0)
	_label.position = Glass.PAD
	# Measured from the text: the label still reports the last line's height for a frame.
	var single: float = face.get_multiline_string_size("A", HORIZONTAL_ALIGNMENT_LEFT, -1, px).y
	var rows: int = maxi(1, roundi(box.y / single))
	var row: float = maxf(face.get_height(px), _label.get_line_height())
	var tall: float = ceilf(rows * row) + float((rows - 1) * _label.get_theme_constant("line_spacing"))
	var inner := Vector2(ceilf(box.x) + 2.0, tall)  # not read back: a set size is held at the label's old minimum
	_label.size = inner
	# CrewTalk.look_text already includes the robot's own name.
	_name.visible = Settings.bubble_names and who in ["lumi", "juno"]
	if _name.visible:
		_name.text = name_of(who)
		_name.add_theme_font_size_override("font_size", Subtitles.font_sizes()[0])
		_name.add_theme_color_override("font_color", _glass.light)
		Subtitles.style_text(_name, level)
		_name.position = Glass.PAD
		_name.size = _name.get_minimum_size()
		_label.position.y += _name.size.y
		inner = Vector2(maxf(inner.x, _name.size.x), inner.y + _name.size.y)
	_glass.size = inner + Glass.PAD * 2.0


func _process(_delta: float) -> void:
	_place()


## Where the bubble goes for a head at `head` (px): to that one's own side, or the other side when the
## screen ends there. Pure (tested).
static func corner(head: Vector2, box: Vector2, view: Vector2, p_who: String) -> Vector2:
	var link: Vector2 = LINKS[p_who]
	var at := Vector2(head.x + link.x - (box.x if link.x < 0.0 else 0.0), head.y + link.y - box.y)
	if at.x < MARGIN or at.x + box.x > view.x - MARGIN:
		at.x = head.x - link.x - (0.0 if link.x < 0.0 else box.x)
	return at.clamp(Vector2(MARGIN, MARGIN), (view - box - Vector2(MARGIN, MARGIN)).max(Vector2(MARGIN, MARGIN)))


## A pinned goal stays in the corner. If a bubble reaches it, try
## the other side of the speaker first, then just below the card.
static func beside_goal(head: Vector2, box: Vector2, view: Vector2, p_who: String, goal: Rect2) -> Vector2:
	var at := corner(head, box, view, p_who)
	if not goal.has_area() or not Rect2(at, box).intersects(goal):
		return at
	var other := corner(head, box, view, "lumi" if p_who == "juno" else "juno")
	if not Rect2(other, box).intersects(goal):
		return other
	var below := Vector2(at.x, goal.end.y + 8.0)
	if below.y + box.y <= view.y - MARGIN and not Rect2(below, box).has_point(head):
		return below
	# At large type the two panels can be taller than the whole view.
	var left := Vector2(goal.position.x - 8.0 - box.x, at.y)
	if Rect2(left, box).has_point(head):
		left.y = head.y + 8.0
	if left.x >= MARGIN and left.y + box.y <= view.y - MARGIN:
		return left
	return at


func _place() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(_of) or not _of.is_inside_tree():
		_glass.visible = false
		return
	var up: Vector3 = _of.global_basis.y.normalized()
	var head3: Vector3 = _of.global_position + up * (JUNO_HEAD_M if who == "juno" else LUMI_HEAD_M)
	_glass.visible = not cam.is_position_behind(head3)
	if not _glass.visible:
		return
	var head: Vector2 = cam.unproject_position(head3)
	var talk := get_parent() as Banter
	var hud := talk.world.get("hud") as HUD if talk and talk.world else null
	var goal := hud.corner_rect() if hud and hud.is_node_ready() else Rect2()
	_glass.position = beside_goal(head, _glass.size, _glass.get_viewport_rect().size, who, goal).round()
	var tip: Vector2 = (head - _glass.position).round()
	if tip != _glass.tip:
		_glass.tip = tip
		_glass.queue_redraw()


class Glass extends Control:
	const PAD := Vector2(16, 10)
	const EDGE := Color("#76daf355")
	var ink: Color
	var light: Color
	var thought: bool = true
	var tip := Vector2.ZERO  # the head, from the bubble's corner

	func _draw() -> void:
		if ink.a > 0.0:
			var sb := StyleBoxFlat.new()
			sb.bg_color = ink
			sb.border_color = EDGE
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(8)
			draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var inset: float = 24.0 if thought else 16.0
		var from := Vector2(clampf(tip.x, inset, size.x - inset), size.y if tip.y > size.y * 0.5 else 0.0)
		var to := tip - from
		if to.length() < 8.0:
			return
		if thought:
			for d: Array in [[0.30, 5.5], [0.56, 3.8], [0.76, 2.5]]:
				var at: Vector2 = from + to * float(d[0])
				draw_circle(at, d[1], Color(ink, maxf(ink.a, 0.6)))
				draw_arc(at, d[1], 0.0, TAU, 20, light, 1.2, true)
		else:
			var end: Vector2 = from + to.limit_length(minf(to.length() * 0.6, 36.0))
			if ink.a > 0.0:
				draw_colored_polygon(PackedVector2Array([from + Vector2(-6, 0), from + Vector2(6, 0), end]), ink)
			draw_line(from + Vector2(-6, 0), end, light, 1.2, true)
			draw_line(from + Vector2(6, 0), end, light, 1.2, true)

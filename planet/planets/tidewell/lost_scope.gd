extends Node
## Looking through the harbour master's spyglass ("The lost ferry"): a round brass-rimmed view with
## its own camera at a lookout. The player turns it until the engraved hair line stands on the place
## the lookout's note describes, and takes the bearing there. A wrong try costs nothing.
##
## The game is not paused; like story/star_peek.gd it borrows the camera, the HUD and Lumi's controls
## and gives them back once its picture covers the screen again. Order at the end: everything is given
## back, then `taken` (only with a bearing), then `closed`.
## The planet is round: level is square to the up direction at the eye, never the world's Y.

signal taken(bearing_deg: float)
signal closed

const Sounds := preload("res://planet/planets/tidewell/lost_sounds.gd")
const LENS := preload("res://planet/planets/tidewell/lost_scope.gdshader")

const FOV: float = 18.0
const YAW_LIMIT: float = 75.0
const PITCH_LIMIT: float = 10.0
const PITCH_START: float = -1.6     # some sea under the marks
const LAYER: int = 15               # over the HUD and its banners, under every screen
const COVER_S: float = 0.28         # the tube comes to the eye
const IRIS_S: float = 0.75
const SETTLE_S: float = 0.8
const RING_S: float = 0.22
const READ_S: float = 2.2           # so long the bearing can be read before the glass goes down
const WEIGHT: float = 7.0           # how closely the glass follows the hand (1/s)
const TURN_FINE: float = 2.5        # degrees a second for a short push ...
const TURN_FULL: float = 15.0       # ... and for one held for RAMP_S
const RAMP_S: float = 0.9
const MOUSE_GAIN: float = 0.3       # of the walking view's turn: the glass magnifies about that much
const HINT_AFTER: int = 3
const MISS_S: float = 6.0
const CARD_TOP: float = 0.60        # the compass card's upper edge, in lens radii under the middle
const CARD_BEND: float = 1.55       # the card's own radius, in lens radii
const INK := Color(0.055, 0.045, 0.035)
const PAPER_INK := Color(0.17, 0.145, 0.12)
const PENCIL := Color(0.23, 0.29, 0.40)

enum Phase { COVER, OPENING, LOOK, SETTLE, READ, CLOSING, UNCOVER }

var is_open: bool = false
var tries: int = 0                  # wrong ones so far

var _world: Node
var _phase: Phase = Phase.COVER
var _t: float = 0.0
var _done: bool = false
var _got: bool = false              # the bearing is taken

var _eye := Vector3.ZERO
var _up := Vector3.UP
var _ahead := Vector3.FORWARD
var _north := Vector3.FORWARD
var _target_yaw: float = 0.0        # degrees right of `ahead`
var _yaw_limit: float = YAW_LIMIT
var _tolerance: float = 1.5
var _fingers: bool = false
var _finger_deg: float = 2.0
var _note: String = ""

var _yaw: float = 0.0               # where the glass points, degrees right of `ahead`
var _pitch: float = PITCH_START
var _hand := Vector2(0.0, PITCH_START)  # where the hand wants it
var _held: float = 0.0
var _from := Vector2.ZERO           # yaw and pitch the settling starts at
var _ring: float = 0.0
var _miss_t: float = 0.0

var _cam: Camera3D
var _before: Camera3D
var _hud: Array[CanvasLayer] = []
var _hidden: Dictionary = {}        # Node3D -> whether it was visible
var _seeing: bool = false

var _root: Control
var _reticle: Control
var _lens: ShaderMaterial
var _slip: Paper
var _hint: Label
var _miss: Label
var _keys: VBoxContainer
var _plate: Plate
var _size := Vector2.ZERO
var _r: float = 295.0               # the glass's radius on the screen
var _rim: float = 19.0


## The lookout's note: a leaf from the log with a rough upper edge, held by a brass pin.
class Paper extends MarginContainer:
	var body: Label

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var edge := PackedVector2Array()
		var steps: int = 26
		for i: int in steps + 1:
			var f: float = float(i) / steps
			edge.append(Vector2(f * w, 2.2 * sin(i * 2.3) + 1.3 * sin(i * 5.1 + 1.0)))
		edge.append(Vector2(w - 1.5, h * 0.55))
		edge.append(Vector2(w + 0.5, h))
		edge.append(Vector2(w * 0.45, h + 1.5))
		edge.append(Vector2(-1.0, h - 0.5))
		edge.append(Vector2(1.0, h * 0.4))
		for k: int in 5:
			draw_set_transform(Vector2(1.0 + k * 0.7, 2.0 + k * 1.5))
			draw_colored_polygon(edge, Color(0, 0, 0, 0.13))
		draw_set_transform(Vector2.ZERO)
		var tint := PackedColorArray()
		for v: Vector2 in edge:
			var age: float = 0.045 * v.x / w + 0.055 * v.y / h
			tint.append(Color(0.905 - age, 0.865 - age * 1.15, 0.765 - age * 1.5))
		draw_polygon(edge, tint)
		edge.append(edge[0])
		draw_polyline(edge, Color(0.36, 0.28, 0.17, 0.45), 1.0, true)
		if body != null:
			var line: float = body.get_line_height() + body.get_theme_constant("line_spacing")
			var y: float = (body.global_position - global_position).y + line - 2.0
			while y < h - 8.0:
				draw_line(Vector2(6.0, y), Vector2(w - 6.0, y), Color(0.30, 0.42, 0.52, 0.17), 1.0)
				y += line
		var pin := Vector2(w * 0.5, 9.0)
		draw_circle(pin + Vector2(1.5, 2.5), 5.0, Color(0, 0, 0, 0.28), true, -1.0, true)
		draw_circle(pin, 5.0, Color(0.42, 0.29, 0.12), true, -1.0, true)
		draw_circle(pin + Vector2(-0.4, -0.5), 4.0, Color(0.70, 0.52, 0.25), true, -1.0, true)
		draw_circle(pin + Vector2(-1.3, -1.6), 1.4, Color(0.95, 0.84, 0.58), true, -1.0, true)


## The little brass plate on the ring that the bearing is engraved in.
class Plate extends Control:
	var text: String = ""
	var px: int = 20

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func fit(at: Vector2, font_px: int) -> void:
		px = font_px
		size = Vector2(UITheme.face("semibold", 1).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 3.4, px * 1.9)
		position = at - size * 0.5
		queue_redraw()

	func _draw() -> void:
		var cut: float = 5.0
		var w: float = size.x
		var h: float = size.y
		var shape := PackedVector2Array([Vector2(cut, 0), Vector2(w - cut, 0), Vector2(w, cut), Vector2(w, h - cut),
				Vector2(w - cut, h), Vector2(cut, h), Vector2(0, h - cut), Vector2(0, cut)])
		for k: int in 4:
			draw_set_transform(Vector2(0.5 * k, 1.5 + k * 1.2))
			draw_colored_polygon(shape, Color(0, 0, 0, 0.17))
		draw_set_transform(Vector2.ZERO)
		var tint := PackedColorArray()
		for v: Vector2 in shape:
			tint.append(Color(0.76, 0.60, 0.34).lerp(Color(0.50, 0.365, 0.17), v.y / h))
		draw_polygon(shape, tint)
		var frame: PackedVector2Array = shape.duplicate()
		frame.append(shape[0])
		draw_polyline(frame, Color(0.20, 0.13, 0.05, 0.8), 1.0, true)
		draw_line(Vector2(cut, 1.5), Vector2(w - cut, 1.5), Color(1.0, 0.92, 0.70, 0.55), 1.0, true)
		for x: float in [px * 0.75, w - px * 0.75]:
			var c := Vector2(x, h * 0.5)
			draw_circle(c, px * 0.17, Color(0.30, 0.20, 0.09), true, -1.0, true)
			draw_circle(c - Vector2(0.3, 0.5), px * 0.13, Color(0.80, 0.65, 0.38), true, -1.0, true)
			draw_line(c - Vector2(px * 0.10, px * 0.05), c + Vector2(px * 0.10, px * 0.05), Color(0.25, 0.16, 0.07), 1.0, true)
		var font: Font = UITheme.face("semibold", 1)
		var base := Vector2(px * 1.7, (h + font.get_ascent(px) - font.get_descent(px)) * 0.5)
		draw_string(font, base + Vector2(0.6, 1.1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1.0, 0.92, 0.70, 0.55))
		draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.13, 0.08, 0.03))


## Puts the spyglass to the eye. opts: eye, ahead, target, north (global; the last three directions),
## tolerance_deg, fingers, finger_deg, note (already translated), hide (Node3D or null), and up if the
## world has no globe to tell it.
static func open(world: Node, opts: Dictionary) -> Node:
	var scope: Node = new()
	scope._setup(world, opts)
	world.add_child(scope)
	return scope


func _setup(world: Node, opts: Dictionary) -> void:
	name = "LostScope"
	add_to_group(StoryScene.FILMS)  # no other story picture starts over it
	_world = world
	_eye = opts["eye"]
	_up = opts["up"] if opts.get("up") is Vector3 else _up_at(world, _eye)
	_up = _up.normalized()
	_north = (opts["north"] as Vector3).slide(_up).normalized()
	_ahead = (opts["ahead"] as Vector3).slide(_up).normalized()
	_target_yaw = _right_of(_ahead, opts["target"])
	_yaw_limit = maxf(YAW_LIMIT, absf(_target_yaw) + 5.0)  # the right bearing can always be reached
	_tolerance = float(opts.get("tolerance_deg", _tolerance))
	_fingers = bool(opts.get("fingers", false))
	_finger_deg = maxf(float(opts.get("finger_deg", _finger_deg)), 0.5)
	_note = str(opts.get("note", ""))
	if is_instance_valid(opts.get("hide")):
		_hidden[opts["hide"]] = true
	is_open = true


static func _up_at(world: Node, eye: Vector3) -> Vector3:
	var orbit: Variant = world.get("orbit")
	return eye if is_instance_valid(orbit) and is_instance_valid(orbit.get("globe")) else Vector3.UP


## Degrees from one direction round to another along the horizon, positive = to the right.
func _right_of(from: Vector3, to: Vector3) -> float:
	return rad_to_deg(atan2(to.dot(from.cross(_up)), to.dot(from)))


func _dir(yaw: float) -> Vector3:
	return _ahead.rotated(_up, -deg_to_rad(yaw))


## Signed degrees still to turn to the right bearing, positive = to the right (for the test player).
func aim_error_deg() -> float:
	return _target_yaw - _yaw


## What the hair line reads: degrees from north, clockwise, 0 to 360.
func bearing_deg() -> float:
	return fposmod(_right_of(_north, _dir(_yaw)), 360.0)


# --- The picture ------------------------------------------------------------------------------------

func _ready() -> void:
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.near = 0.2
	_cam.far = 20000.0
	add_child(_cam)
	_aim()
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	add_child(layer)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UITheme.get_theme()
	layer.add_child(_root)
	_reticle = _full(Control.new())
	_reticle.visible = false
	_reticle.draw.connect(_draw_reticle)
	_lens = ShaderMaterial.new()
	_lens.shader = LENS
	_full(ColorRect.new()).material = _lens
	_build_slip()
	_build_words()
	_root.resized.connect(_fit)
	Settings.changed.connect(_fit)
	_fit()
	_show_words(0.0)
	StoryScene.set_input(_world, false)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sounds.play("glass_open", "whoosh", 1.3, -14.0)


func _full(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(c)
	return c


func _build_slip() -> void:
	_slip = Paper.new()
	var ink := Theme.new()  # the theme's dark halo is made for light text
	ink.set_color("font_shadow_color", "Label", Color.TRANSPARENT)
	_slip.theme = ink
	for side: String in ["left", "right"]:
		_slip.add_theme_constant_override("margin_" + side, 14)
	_slip.add_theme_constant_override("margin_top", 19)
	_slip.add_theme_constant_override("margin_bottom", 12)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	_slip.add_child(rows)
	var head: Label = UITheme.label(tr("From the lookout's log"), 12, Color(0.40, 0.33, 0.25))
	head.add_theme_font_override("font", UITheme.face("cond_semibold"))
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(head)
	var body: Label = UITheme.label(_note, 16, PAPER_INK)
	body.add_theme_font_override("font", UITheme.face("medium"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(body)
	_slip.body = body
	_hint = UITheme.label("", 15, PENCIL)
	_hint.add_theme_font_override("font", UITheme.face("medium"))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.visible = false
	rows.add_child(_hint)
	_slip.minimum_size_changed.connect(_place_slip)
	_root.add_child(_slip)


func _build_words() -> void:
	_miss = UITheme.label("", 15)
	_miss.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_miss.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_miss.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_miss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_miss)
	_keys = VBoxContainer.new()
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.add_theme_constant_override("separation", 6)
	for line: String in [tr("[k]{@look} {@move}[/k][p]{@look}[/p]  turn"), tr("{interact}  take the bearing"),
			tr("[k]{pause}[/k][p]{ui_cancel}[/p]  step back")]:
		_keys.add_child(PromptLabel.new(line, 13, Color(UITheme.CREAM, 0.8)))
	_keys.minimum_size_changed.connect(_place_keys)
	_root.add_child(_keys)
	_plate = Plate.new()
	_plate.modulate.a = 0.0
	_root.add_child(_plate)


## Sizes for this window and interface scale: the glass leaves room for the slip and a line below.
func _fit() -> void:
	_size = _root.size
	_r = minf(_size.y * 0.41, _size.x * 0.31)
	_rim = _r * 0.066
	_lens.set_shader_parameter("area", _size)
	_lens.set_shader_parameter("radius", _r)
	_lens.set_shader_parameter("rim", _rim)
	var tight: bool = _size.y < 600.0
	_slip.body.add_theme_font_size_override("font_size", 13 if tight else 16)
	_hint.add_theme_font_size_override("font_size", 13 if tight else 15)
	_miss.add_theme_font_size_override("font_size", 13 if tight else 15)
	_place_slip()
	_place_keys()
	var under: float = _size.y * 0.5 + _r + _rim
	var half: float = minf(_r, _size.x * 0.5 - _slip.position.x - _slip.size.x - 8.0)
	_miss.position = Vector2(_size.x * 0.5 - half, under + 2.0)
	_miss.size = Vector2(half * 2.0, _size.y - under - 4.0)
	_fit_plate()
	_reticle.queue_redraw()


## At the lower left, growing upward with its words.
func _place_slip() -> void:
	var margin: float = _size.x * 0.018
	var w: float = clampf(_size.x * 0.5 - _r * 1.0 - margin, 190.0, 320.0)
	_slip.size = Vector2(w, 0.0)
	_slip.position = Vector2(margin, _size.y - _slip.size.y - margin)


func _place_keys() -> void:
	var margin: float = _size.x * 0.02
	_keys.size = Vector2.ZERO
	_keys.position = _size - _keys.size - Vector2(margin, margin)


func _fit_plate() -> void:
	_plate.fit(_size * 0.5 + Vector2(0.0, _r + _rim * 0.35), roundi(_px(0.068)))


func _px(share: float) -> float:
	return maxf(_r * share * Settings.text_factor(), 11.0)


func _show_words(a: float) -> void:
	_slip.modulate.a = a
	_keys.modulate.a = a


## A line cut into the glass: dark, with the light on its lower side.
func _engrave(a: Vector2, b: Vector2, w: float, strength: float = 1.0) -> void:
	_reticle.draw_line(a + Vector2(0.9, 0.9), b + Vector2(0.9, 0.9), Color(1.0, 0.98, 0.92, 0.42 * strength), w, true)
	_reticle.draw_line(a, b, Color(INK, 0.92 * strength), w, true)


func _engrave_text(font: Font, at: Vector2, s: String, px: int) -> void:
	var w: float = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var from := at - Vector2(w * 0.5, 0.0)
	_reticle.draw_string_outline(font, from, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(1.0, 0.98, 0.92, 0.34))
	_reticle.draw_string(font, from, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(INK, 0.95))


func _draw_reticle() -> void:
	var c: Vector2 = _size * 0.5
	var card: float = c.y + _r * CARD_TOP
	_engrave(Vector2(c.x, c.y - _r), Vector2(c.x, card), 1.3)
	if _fingers:
		_draw_fingers(c)
	_draw_card(c, card)


## The finger scale lies just under the horizon, so that its strokes stand up to it.
func _draw_fingers(c: Vector2) -> void:
	var focal: float = _size.y * 0.5 / tan(deg_to_rad(FOV) * 0.5)
	var y: float = c.y + _r * 0.17
	var font: Font = UITheme.face("cond_semibold")
	var px: int = roundi(_px(0.055))
	var reach: float = _r * 0.86
	var far: float = 0.0
	var k: int = 1
	while true:
		var half: float = focal * tan(deg_to_rad((k - 0.5) * _finger_deg))
		var x: float = focal * tan(deg_to_rad(k * _finger_deg))
		if x > reach:
			break
		for s: float in [-1.0, 1.0]:
			_engrave(Vector2(c.x + s * half, y), Vector2(c.x + s * half, y - _r * 0.035), 1.0, 0.8)
			_engrave(Vector2(c.x + s * x, y), Vector2(c.x + s * x, y - _r * 0.10), 1.2)
			_engrave_text(font, Vector2(c.x + s * x, y + px * 1.05), str(k), px)
		far = x
		k += 1
	_engrave(Vector2(c.x - far, y), Vector2(c.x + far, y), 1.0)
	# What one step is: a bracket under the first one.
	var one: float = focal * tan(deg_to_rad(_finger_deg))
	var by: float = y + px * 1.45
	_engrave(Vector2(c.x + 3.0, by), Vector2(c.x + one - 3.0, by), 1.0, 0.8)
	for x: float in [c.x + 3.0, c.x + one - 3.0]:
		_engrave(Vector2(x, by), Vector2(x, by - px * 0.3), 1.0, 0.8)
	var word: String = tr("one finger")
	var w: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_engrave_text(font, Vector2(c.x + maxf(one * 0.5, w * 0.5 + 6.0), by + px * 1.1), word, px)


## The compass card, a drum seen from its side: it turns under the hair line with the bearing.
func _draw_card(c: Vector2, top: float) -> void:
	var drum: float = _r * CARD_BEND
	var widest: float = asin(minf(sqrt(1.0 - CARD_TOP * CARD_TOP) / CARD_BEND, 1.0)) + 0.04
	var strips: int = 24
	var bottom: float = c.y + _r + 2.0
	for i: int in strips:
		var a0: float = lerpf(-widest, widest, float(i) / strips)
		var a1: float = lerpf(-widest, widest, float(i + 1) / strips)
		var t0: Color = _card_tint(a0)
		var t1: Color = _card_tint(a1)
		var x0: float = c.x + sin(a0) * drum
		var x1: float = c.x + sin(a1) * drum
		var y0: float = top + _card_bow(a0)
		var y1: float = top + _card_bow(a1)
		_reticle.draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, bottom), Vector2(x0, bottom)]),
				PackedColorArray([t0, t1, t1.darkened(0.35), t0.darkened(0.35)]))
		_reticle.draw_line(Vector2(x0, y0 - 1.0), Vector2(x1, y1 - 1.0), Color(0.05, 0.04, 0.03, 0.85), 2.0, true)
	var bearing: float = bearing_deg()
	var font: Font = UITheme.face("semibold")
	var px: int = roundi(_px(0.074))
	var small: int = roundi(_px(0.060))
	var span: int = ceili(rad_to_deg(widest))
	for d: int in range(floori(bearing) - span, ceili(bearing) + span + 1):
		var a: float = deg_to_rad(d - bearing)
		if absf(a) > widest:
			continue
		var x: float = c.x + sin(a) * drum
		var y: float = top + _card_bow(a) + 1.0
		var thin: float = cos(a)
		var length: float = 0.085 if d % 10 == 0 else (0.062 if d % 5 == 0 else 0.036)
		_reticle.draw_line(Vector2(x, y), Vector2(x, y + _r * length), Color(INK, 0.9 if d % 5 == 0 else 0.6), (1.8 if d % 10 == 0 else 1.1) * thin, true)
		if d % 10 != 0:
			continue
		var deg: int = posmod(d, 360)
		var number: String = str(deg)
		_reticle.draw_set_transform(Vector2(x, y + _r * 0.095 + font.get_ascent(px)), 0.0, Vector2(thin, 1.0))
		_reticle.draw_string(font, Vector2(-font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, 0.0), number, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)
		if deg % 90 == 0:
			@warning_ignore("integer_division")
			var wind: String = [tr("N", "compass"), tr("E", "compass"), tr("S", "compass"), tr("W", "compass")][deg / 90]
			_reticle.draw_string(font, Vector2(-font.get_string_size(wind, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x * 0.5, small * 1.05), wind, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(0.50, 0.13, 0.08))
		_reticle.draw_set_transform(Vector2.ZERO)
	# The brass lubber point the hair line ends in.
	var w: float = _r * 0.026
	var tip := Vector2(c.x, top + _card_bow(0.0) + _r * 0.028)
	_reticle.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-w, -w * 1.9), tip + Vector2(w, -w * 1.9)]), Color(0.16, 0.10, 0.04))
	_reticle.draw_colored_polygon(PackedVector2Array([tip - Vector2(0, 2.4), tip + Vector2(-w * 0.72, -w * 1.7), tip + Vector2(w * 0.72, -w * 1.7)]), Color(0.78, 0.60, 0.31))


func _card_bow(a: float) -> float:
	return _r * 0.28 * (cos(a) - 1.0)


func _card_tint(a: float) -> Color:
	return Color(0.87, 0.835, 0.74).darkened(clampf(pow(absf(a) / 0.62, 2.0) * 0.6, 0.0, 0.7))


# --- Looking ---------------------------------------------------------------------------------------

func _aim() -> void:
	var dir: Vector3 = _dir(_yaw)
	dir = dir.rotated(dir.cross(_up), deg_to_rad(_pitch))
	_cam.look_at_from_position(_eye, _eye + dir, _up)


## Swaps between the player's view and the spyglass's; only while the tube covers the screen.
func _see(on: bool) -> void:
	if on == _seeing:
		return
	_seeing = on
	_reticle.visible = on
	if on:
		_before = get_viewport().get_camera_3d()
		for n: Node3D in _people():
			_hidden[n] = true
		for n: Node3D in _hidden:
			_hidden[n] = n.visible
			n.visible = false
		_hud = HoloFrame.hide_hud(get_tree(), LAYER)
		_cam.current = true
		return
	for n: Variant in _hidden:
		if is_instance_valid(n):
			(n as Node3D).visible = _hidden[n]
	HoloFrame.show_hud(_hud)
	if is_instance_valid(_before) and _before.is_inside_tree():
		_before.current = true


## Lumi stands where the eye is and Juno beside him: they are out of the picture meanwhile.
func _people() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var lumi: Variant = _world.get("patch") if is_instance_valid(_world) else null
	if is_instance_valid(lumi) and is_instance_valid(lumi.get("model")):
		out.append(lumi.get("model") as Node3D)
	var juno: GlimDirector = GlimDirector.of(_world) if is_instance_valid(_world) else null
	if juno != null and is_instance_valid(juno.bot):
		out.append(juno.bot)
	return out


## Before the world's own keys, so nothing opens or acts under the glass.
func _input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventMouseMotion:
		if _phase == Phase.LOOK and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var by: Vector2 = SphereInput.mouse_look(event as InputEventMouseMotion, -1.0 if Settings.invert_y else 1.0)
			by *= rad_to_deg(Settings.mouse_sensitivity) * MOUSE_GAIN
			_push(Vector2(by.x, -by.y))
		return
	if not StoryScene.is_press(event):
		return
	if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # the pointer came loose in another window
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or CloseButton.leaves(event):
		_leave()
	elif event.is_action_pressed("interact"):
		if _phase == Phase.LOOK:
			_take()
		elif _phase == Phase.READ and _t > 0.5:
			_leave()
	get_viewport().set_input_as_handled()


func _push(by: Vector2) -> void:
	_hand.x = clampf(_hand.x + by.x, -_yaw_limit, _yaw_limit)
	_hand.y = clampf(_hand.y + by.y, -PITCH_LIMIT, PITCH_LIMIT)


func _take() -> void:
	if absf(aim_error_deg()) <= _tolerance:
		_got = true
		_miss_t = 0.0
		_hint.modulate.a = 0.0
		_from = Vector2(_yaw, _pitch)
		_to(Phase.SETTLE)
		return
	tries += 1
	_miss.text = tr("The hair line isn't on what the note describes yet.")
	_miss_t = MISS_S
	Sounds.play("glass_miss", "clunk", 1.5, -16.0)


func _leave() -> void:
	if _phase == Phase.CLOSING or _phase == Phase.UNCOVER:
		return
	if _phase == Phase.COVER:  # the world is still in view: just lower the tube
		_t = COVER_S - minf(_t, COVER_S)
		_phase = Phase.UNCOVER
		return
	# An iris still opening closes from where it is.
	var opened: float = clampf(_t / IRIS_S, 0.0, 1.0) if _phase == Phase.OPENING else 1.0
	_to(Phase.CLOSING)
	_t = (1.0 - opened) * IRIS_S


func _to(phase: Phase) -> void:
	_phase = phase
	_t = 0.0


func _process(delta: float) -> void:
	if _done:
		return
	var dt: float = minf(delta, 0.1)
	_t += dt
	StoryScene.set_input(_world, false)  # a banner or a menu may have given them back
	match _phase:
		Phase.COVER:
			_picture(_t / COVER_S, 0.0)
			if _t >= COVER_S:
				_see(true)
				_to(Phase.OPENING)
		Phase.OPENING:
			_picture(1.0, _t / IRIS_S)
			if _t >= IRIS_S:
				_to(Phase.LOOK)
		Phase.LOOK:
			_turn(dt)
			_help()
		Phase.SETTLE:
			_settle()
		Phase.READ:
			_plate.modulate.a = clampf(_t / 0.35, 0.0, 1.0)
			if _t >= READ_S:
				_leave()
		Phase.CLOSING:
			_picture(1.0, 1.0 - _t / IRIS_S)
			if _t >= IRIS_S:
				_see(false)
				_to(Phase.UNCOVER)
		Phase.UNCOVER:
			_picture(1.0 - _t / COVER_S, 0.0)
			if _t >= COVER_S:
				_finish()
				return
	_miss_t = maxf(_miss_t - dt, 0.0)
	_miss.modulate.a = clampf(_miss_t / 0.4, 0.0, 1.0)


## cover: how far the tube is at the eye; opened: how far the iris is open. With reduced motion the
## glass clears instead.
func _picture(cover: float, opened: float) -> void:
	var o: float = smoothstep(0.0, 1.0, opened)
	_lens.set_shader_parameter("fade", clampf(cover, 0.0, 1.0))
	_lens.set_shader_parameter("iris", 1.0 if Settings.reduced_motion else o)
	_lens.set_shader_parameter("shade", 1.0 - o if Settings.reduced_motion else 0.0)
	_show_words(smoothstep(0.3, 1.0, opened))
	if _phase == Phase.CLOSING:
		_plate.modulate.a = minf(_plate.modulate.a, o)
		_miss_t = minf(_miss_t, o * 0.4)


## Keys and sticks turn finely at first and faster while held; the glass follows with some weight.
func _turn(dt: float) -> void:
	var look: Vector2 = Input.get_vector("look_left", "look_right", "look_up", "look_down")
	var move: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	look.y *= -1.0 if Settings.invert_y else 1.0
	var by: Vector2 = (look * Settings.stick_sensitivity + move).limit_length(2.0)
	_held = minf(_held + dt, RAMP_S) if by != Vector2.ZERO else 0.0
	var rate: float = lerpf(TURN_FINE, TURN_FULL, smoothstep(0.0, 1.0, _held / RAMP_S))
	_push(Vector2(by.x, -by.y) * minf(by.length(), 1.0) * rate * dt)
	var k: float = SphereMath.damp(WEIGHT, dt)
	_point(lerpf(_yaw, _hand.x, k), lerpf(_pitch, _hand.y, k))


func _point(yaw: float, pitch: float) -> void:
	Sounds.loop("glass_turn", clampf(absf(yaw - _yaw) / maxf(get_process_delta_time(), 0.001) / TURN_FULL, 0.0, 1.0))
	if is_equal_approx(yaw, _yaw) and is_equal_approx(pitch, _pitch):
		return
	_yaw = yaw
	_pitch = pitch
	_aim()
	_reticle.queue_redraw()


## After a few misses somebody has pencilled the way under the note.
func _help() -> void:
	if tries < HINT_AFTER or absf(aim_error_deg()) <= _tolerance:
		return
	_hint.text = tr("Try a little further to the right.") if aim_error_deg() > 0.0 else tr("Try a little further to the left.")
	_hint.visible = true


## The hair line comes to rest on the exact bearing, then the ring clicks round one stroke.
func _settle() -> void:
	var e: float = smoothstep(0.0, 1.0, _t / SETTLE_S)
	_point(lerpf(_from.x, _target_yaw, e), lerpf(_from.y, PITCH_START, e))
	if _t < SETTLE_S:
		return
	if _ring == 0.0:
		Sounds.play("glass_bearing", "click", 0.75, -3.0)
		_plate.text = tr("Bearing %d°") % posmod(roundi(bearing_deg()), 360)
		_fit_plate()
	_ring = minf((_t - SETTLE_S) / RING_S + 0.001, 1.0)
	if not Settings.reduced_motion:
		_lens.set_shader_parameter("turn", deg_to_rad(5.0) * smoothstep(0.0, 1.0, _ring))
	if _ring >= 1.0:
		_to(Phase.READ)


func _finish() -> void:
	var bearing: float = bearing_deg()
	_give_back()
	if _got:
		taken.emit(bearing)
	closed.emit()
	queue_free()


## Everything borrowed goes back, however the glass is left. The closing press is long over by now.
func _give_back() -> void:
	if _done:
		return
	_done = true
	is_open = false
	remove_from_group(StoryScene.FILMS)
	_see(false)
	StoryScene.set_input(_world, true)


func _exit_tree() -> void:
	Sounds.loop("glass_turn", 0.0)
	_give_back()

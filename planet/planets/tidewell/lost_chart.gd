extends CanvasLayer
## The sea chart of "The lost ferry" (lost_run.gd): an old harbour chart on a table. Each lookout's
## bearing is a pencil line drawn along a parallel ruler; where the three cross, the player sets the
## brass dividers and Lumi pencils a ring. The tree is paused while it is open, like
## ui/document_view.gd. Metres are measured from the chart's middle, x east and y north.

signal marked
signal closed

const Sounds := preload("res://planet/planets/tidewell/lost_sounds.gd")
const PAPER := preload("res://planet/planets/tidewell/lost_chart_paper.gdshader")
const TABLE := preload("res://planet/planets/tidewell/lost_chart_table.gdshader")
## Everything printed is laid out for a chart square this wide and scaled to the screen.
const REF: float = 606.0
const INK := Color(0.21, 0.155, 0.105)
const SEPIA := Color(0.36, 0.26, 0.17)
const LAND := Color(0.845, 0.605, 0.345, 0.52)
const LEAD := Color(0.13, 0.14, 0.19, 0.88)
## The dividers start slowly, so a tap is a hair's breadth, and run when the key is held.
const PIN_SLOW: float = 26.0
const PIN_FAST: float = 250.0
const PIN_RAMP_S: float = 1.1
const MOUSE_GAIN: float = 0.55
const INK_S: float = 2.1
const RING_S: float = 0.7
const NAME_S: float = 0.9
const REST_S: float = 1.7

enum { IDLE, INKING, MARKING, SETTLING, RINGING, DONE }

var is_open: bool = false
var _state: int = IDLE
var _t: float = 0.0
var _shown: int = 0
var _marking: bool = false
var _ringed: bool = false
var _pin: Vector2 = Vector2.ZERO  # metres
var _pin_from: Vector2 = Vector2.ZERO
var _held_s: float = 0.0
var _press: float = 0.0  # 0 = the dividers hover, 1 = their points are in the paper
var _tools_a: float = 0.0  # how far the dividers have arrived
var _say_t: float = 0.0

var _half: float = 1.0
var _posts: Array[Dictionary] = []
var _cross: Vector2 = Vector2.ZERO
var _tolerance: float = 60.0

# The printed chart, in REF units with y down.
var _land: Array[PackedVector2Array] = []
var _land_tris: Array[PackedInt32Array] = []
var _lakes: Array[PackedVector2Array] = []
var _lines_out: Array[PackedVector2Array] = []
var _hatch: PackedVector2Array = []
var _depths: Array[Dictionary] = []
var _names: Array[Vector2] = []
var _taken: Array[Rect2] = []  # where nothing else may be printed
var _word_at: Vector2 = Vector2.ZERO
var _deg_at: Array[Vector2] = []  # x along the bearing, y = -1 above or 1 below it
var _soft: Image
var _coast: Image
var _tracing: int = -1  # the worker that follows the shores

var _k: float = 1.0
var _hidden_hud: Array[CanvasLayer] = []
var _was_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _was_paused: bool = false
var _fade: Tween

var _root: Control
var _table: ColorRect
var _sheet: ColorRect
var _print: Control
var _map: Control
var _ink: Control
var _pencil: Control
var _tools: Control
var _hint: PromptLabel
var _plate: PanelContainer
var _say: Label


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	_table = _shaded(TABLE)
	_table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet = _shaded(PAPER)
	_print = _canvas(_root, _draw_print)
	_map = _canvas(_root, _draw_map)
	_map.clip_contents = true
	_ink = _canvas(_map, _draw_ink)
	_pencil = _canvas(_root, _draw_notes)
	_tools = _canvas(_root, _draw_tools)
	_plate = PanelContainer.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_theme_stylebox_override("panel", UITheme.box(Color(0.075, 0.05, 0.035, 0.92), Color(0.62, 0.47, 0.24, 0.55), 1, 3, 11))
	_plate.visible = false
	_root.add_child(_plate)
	_say = UITheme.label("", 16, UITheme.CREAM)
	_plate.add_child(_say)
	_hint = PromptLabel.new("", 14, Color(0.80, 0.76, 0.69))
	_hint.align_center = true
	_root.add_child(_hint)
	_root.resized.connect(_layout)
	_root.visible = false
	set_process(false)


func _exit_tree() -> void:
	_wait_for_print()
	if is_open:
		is_open = false
		_give_back()


func _shaded(shader: Shader) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = shader
	r.material = m
	_root.add_child(r)
	return r


func _canvas(under: Control, painter: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(painter)
	under.add_child(c)
	return c


# --- What the run calls -------------------------------------------------------------------

## data: "image" coast mask (square, bright = land, north up) or null, "half_m", "posts"
## [{"at": Vector2, "name": String, "deg": float}], "cross": Vector2, "tolerance_m": float.
func setup(data: Dictionary) -> void:
	_half = maxf(float(data.get("half_m", 1.0)), 1.0)
	_cross = data.get("cross", Vector2.ZERO)
	_tolerance = float(data.get("tolerance_m", 60.0))
	_posts.clear()
	for p: Dictionary in data.get("posts", []):
		_posts.append(p)
	# Following the shores takes a tenth of a second, so a worker does it while the game runs on.
	_wait_for_print()
	_tracing = WorkerThreadPool.add_task(_trace.bind(data.get("image") as Image), false, "lost_chart")


## Joins the worker and prints what has to keep clear of the shores.
func _wait_for_print() -> void:
	if _tracing < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_tracing)
	_tracing = -1
	_place_names()
	_sound_depths()


## shown = how many bearings are on the chart; fresh = the last one is drawn now, with ruler and
## pencil; marking = then the player sets the dividers on the crossing.
func open(shown: int, fresh: bool, marking: bool) -> void:
	if is_open:
		return
	_wait_for_print()
	is_open = true
	_shown = clampi(shown, 0, _posts.size())
	_marking = marking
	_ringed = false
	_press = 0.0
	_tools_a = 0.0
	_plate.visible = false
	_say_t = 0.0
	# Well away from the crossing, so there is something to do.
	_pin = Vector2(-0.42 if _cross.x > 0.0 else 0.42, -0.36 if _cross.y > 0.0 else 0.36) * _half
	_hidden_hud = HoloFrame.hide_hud(get_tree(), layer)
	_was_paused = get_tree().paused
	_was_mouse = Input.mouse_mode
	get_tree().paused = true
	_root.visible = true
	_layout()
	if _fade and _fade.is_valid():
		_fade.kill()
	_root.modulate.a = 0.0
	_fade = create_tween()
	_fade.tween_property(_root, "modulate:a", 1.0, 0.25)
	set_process(true)
	Sounds.play("chart_open", "whoosh", 1.4, -12.0)
	if fresh and _shown > 0:
		_enter(INKING)
	else:
		_enter(MARKING if marking else IDLE)


func close() -> void:
	if not is_open:
		return
	is_open = false
	set_process(false)
	_root.visible = false
	_give_back()
	closed.emit()


## Where the dividers stand, in metres from the chart's middle.
func pin_at() -> Vector2:
	return _pin


func _give_back() -> void:
	HoloFrame.show_hud(_hidden_hud)
	Input.mouse_mode = _was_mouse
	if is_inside_tree():
		get_tree().paused = _was_paused


## The coast mask of a square of sea: sample(Vector2 in -1..1, x east, y north) -> bool land. It
## looks closely only where the shore runs, because one sample is a search over the globe.
static func bake(sample: Callable, size: int) -> Image:
	const STEP: int = 4
	var img := Image.create_empty(size, size, false, Image.FORMAT_L8)
	var n: int = ceili(float(size) / STEP) + 1
	var at := func(x: int, y: int) -> bool:
		return bool(sample.call(Vector2((x + 0.5) / size * 2.0 - 1.0, 1.0 - (y + 0.5) / size * 2.0)))
	var rough := PackedByteArray()
	rough.resize(n * n)
	for j: int in n:
		for i: int in n:
			rough[j * n + i] = 1 if at.call(mini(i * STEP, size - 1), mini(j * STEP, size - 1)) else 0
	for j: int in n - 1:
		for i: int in n - 1:
			var sum: int = rough[j * n + i] + rough[j * n + i + 1] + rough[(j + 1) * n + i] + rough[(j + 1) * n + i + 1]
			if sum == 4:
				img.fill_rect(Rect2i(i * STEP, j * STEP, STEP, STEP), Color.WHITE)
			elif sum > 0:
				for y: int in range(j * STEP, mini((j + 1) * STEP, size)):
					for x: int in range(i * STEP, mini((i + 1) * STEP, size)):
						if at.call(x, y):
							img.set_pixel(x, y, Color.WHITE)
	return img


# --- Input -------------------------------------------------------------------------------

## _input, not _unhandled_input: a click must not reach a button that waits behind the chart.
func _input(event: InputEvent) -> void:
	if not is_open:
		return
	var motion := event as InputEventMouseMotion
	if motion:
		if _state == MARKING:
			_move_pin(motion.relative * MOUSE_GAIN)
		get_viewport().set_input_as_handled()
		return
	var click := event as InputEventMouseButton
	var go: bool = event.is_action_pressed("interact") or (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT)
	var leave: bool = event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or CloseButton.leaves(event)
	if go or leave:
		get_viewport().set_input_as_handled()
		_pressed(go)
	elif click:
		get_viewport().set_input_as_handled()


func _pressed(go: bool) -> void:
	match _state:
		INKING:
			_enter(MARKING if _marking else IDLE)
		MARKING:
			if go:
				_try_mark()
			else:
				close()  # nothing is lost: the lines stay, the mark can be made later
		SETTLING, RINGING:
			_ring_done()
		_:
			close()


func _try_mark() -> void:
	var off: float = _pin.distance_to(_cross)
	if off <= _tolerance:
		_pin_from = _pin
		_enter(SETTLING)
		return
	Sounds.play("chart_miss", "tick", 0.8, -10.0)
	if off < _tolerance * 3.5:
		_tell(tr("Very close. The crossing is a pencil's width away."))
	elif off < _half * 0.45:
		_tell(tr("Not here. Follow the lines to the spot where all three meet."))
	else:
		_tell(tr("Only fish out here. The three lines meet somewhere else."))


func _tell(text: String) -> void:
	_say.text = text
	_say_t = 4.5
	_plate.modulate.a = 1.0
	_plate.visible = true
	_seat_plate()


## The short line sits on the chart's lower edge, over the border and not over the crossing.
func _seat_plate() -> void:
	_say.add_theme_font_size_override("font_size", 14 if _k < 0.8 else 16)
	_plate.reset_size()
	_plate.position = Vector2(_map.position.x + (_map.size.x - _plate.size.x) * 0.5, _map.position.y + _map.size.y - _plate.size.y - 8.0 * _k).round()


func _move_pin(px: Vector2) -> void:
	var step: Vector2 = px / (REF * _k) * _half * 2.0
	_pin = (_pin + Vector2(step.x, -step.y)).clamp(Vector2.ONE * -_half, Vector2.ONE * _half)


# --- The states --------------------------------------------------------------------------

func _enter(state: int) -> void:
	_state = state
	_t = 0.0
	match state:
		INKING:
			_hint.set_template(tr("{interact}  skip"))
			Sounds.play("chart_ruler", Audio.material_sound("wood"), 1.1, -16.0)
		MARKING:
			_hint.set_template(tr("{@move}[k]  or mouse[/k]   move the dividers        {interact}   mark the spot        {ui_cancel}   later"))
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		SETTLING:
			_plate.visible = false
			_hint.set_template("")
		RINGING:
			_ringed = true
			Sounds.play("chart_dividers", "clink", 1.2, -14.0)
			Sounds.play("chart_ring", Audio.material_sound("paper"), 1.5, -18.0)
		_:
			_hint.set_template(tr("{interact}  [k]/ Esc  [/k]close"))
	if state != MARKING:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_redraw()


func _ring_done() -> void:
	_pin = _cross
	_ringed = true
	_plate.visible = false
	_enter(DONE)
	marked.emit()


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.1)
	var before: float = _t
	_t += dt
	if _say_t > 0.0:
		_say_t -= dt
		_plate.modulate.a = clampf(_say_t / 0.5, 0.0, 1.0)
	var calm: bool = Settings.reduced_motion
	_tools_a = move_toward(_tools_a, 1.0 if _state in [MARKING, SETTLING] else 0.0, 1.0 if calm else dt / 0.35)
	match _state:
		INKING:
			if before < 0.6 and _t >= 0.6:
				Sounds.play("chart_line", Audio.material_sound("paper"), 1.6, -17.0)
			if _t >= (0.6 if calm else INK_S):
				_enter(MARKING if _marking else IDLE)
		MARKING:
			var v: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
			_held_s = _held_s + dt if v.length() > 0.05 else 0.0
			if _held_s > 0.0:
				var pace: float = lerpf(PIN_SLOW, PIN_FAST, pow(clampf(_held_s / PIN_RAMP_S, 0.0, 1.0), 2.0))
				_move_pin(v * v.length() * pace * _k * dt)
		SETTLING:
			var s: float = 1.0 if calm else smoothstep(0.0, 0.4, _t)
			_pin = _pin_from.lerp(_cross, s)
			_press = s
			if s >= 1.0 and _t >= 0.45:
				_enter(RINGING)
		RINGING:
			if _t >= (0.4 if calm else RING_S + NAME_S + 0.15):
				_ring_done()
		DONE:
			if _t >= REST_S:
				close()
				return
	if _state != IDLE or _tools_a > 0.0 or before == 0.0:
		_redraw()


func _redraw() -> void:
	_ink.queue_redraw()
	_pencil.queue_redraw()
	_tools.queue_redraw()


# --- Making the print --------------------------------------------------------------------

## The mask's shores as smooth lines, all in REF units.
func _trace(mask: Image) -> void:
	_land.clear()
	_land_tris.clear()
	_lakes.clear()
	_lines_out.clear()
	_hatch = PackedVector2Array()
	_soft = null
	_coast = null
	if mask == null or mask.is_empty():
		return
	var img: Image = mask.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_L8)
	_soft = img.duplicate()
	_soft.resize(16, 16, Image.INTERPOLATE_LANCZOS)
	_soft.resize(80, 80, Image.INTERPOLATE_CUBIC)
	# A light blur takes the steps out of the cells before the shore is traced.
	img.resize(150, 150, Image.INTERPOLATE_LANCZOS)
	img.resize(256, 256, Image.INTERPOLATE_CUBIC)
	_coast = img
	var dry: Array[PackedVector2Array] = _shores(img, false)
	var wet: Array[PackedVector2Array] = _shores(img, true)
	for shore: PackedVector2Array in dry:
		var tris: PackedInt32Array = Geometry2D.triangulate_polygon(shore)
		if tris.is_empty():
			continue
		_land.append(shore)
		_land_tris.append(tris)
		for ring: PackedVector2Array in Geometry2D.offset_polygon(shore, 2.6, Geometry2D.JOIN_ROUND):
			if not Geometry2D.is_polygon_clockwise(ring):
				ring.append(ring[0])
				_lines_out.append(ring)
		_hatch_shore(shore)
	var paper := Rect2(1.0, 1.0, REF - 2.0, REF - 2.0)
	for lake: PackedVector2Array in wet:
		var inside: bool = true
		for p: Vector2 in lake:
			inside = inside and paper.has_point(p)
		if inside and not Geometry2D.triangulate_polygon(lake).is_empty():
			_lakes.append(lake)


func _shores(img: Image, invert: bool) -> Array[PackedVector2Array]:
	var n: int = img.get_width()
	var data: PackedByteArray = img.get_data()
	var rgba := PackedByteArray()
	rgba.resize(n * n * 2)
	for i: int in n * n:
		rgba[i * 2 + 1] = 255 if (data[i] > 127) != invert else 0
	var bits := BitMap.new()
	bits.create_from_image_alpha(Image.create_from_data(n, n, false, Image.FORMAT_LA8, rgba), 0.5)
	var out: Array[PackedVector2Array] = []
	for poly: PackedVector2Array in bits.opaque_to_polygons(Rect2i(0, 0, n, n), 0.6):
		var pts := PackedVector2Array()
		for p: Vector2 in poly:
			# Land that runs off the chart keeps running, so its cut edge is never drawn.
			if p.x <= 1.0: p.x = -16.0
			if p.y <= 1.0: p.y = -16.0
			if p.x >= n - 1.0: p.x = n + 16.0
			if p.y >= n - 1.0: p.y = n + 16.0
			pts.append(p * REF / n)
		if pts.size() < 4:
			continue
		for turn: int in 2:
			var soft := PackedVector2Array()
			for i: int in pts.size():
				var a: Vector2 = pts[i]
				var b: Vector2 = pts[(i + 1) % pts.size()]
				soft.append(a.lerp(b, 0.25))
				soft.append(a.lerp(b, 0.75))
			pts = soft
		if Geometry2D.is_polygon_clockwise(pts):
			pts.reverse()
		# A hair of offset mends a shore that crosses itself; such a one could not be filled.
		for whole: PackedVector2Array in Geometry2D.offset_polygon(pts, 0.05):
			if not Geometry2D.is_polygon_clockwise(whole):
				out.append(whole)
	return out


## The engraver's short strokes from the shore out to sea, a little uneven like a hand's.
func _hatch_shore(shore: PackedVector2Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41 + _land.size()
	var run: float = 0.0
	for i: int in shore.size():
		var a: Vector2 = shore[i]
		var b: Vector2 = shore[(i + 1) % shore.size()]
		var d: Vector2 = b - a
		var far: float = d.length()
		if far < 0.001:
			continue
		var out: Vector2 = d.orthogonal() / far  # _shores() turns every shore the same way round
		while run < far:
			var p: Vector2 = a + d * (run / far)
			_hatch.append(p + out * 2.6)
			_hatch.append(p + out * (5.4 + rng.randf() * 2.6))
			run += 2.7 + rng.randf() * 0.5
		run -= far


func _to_ref(m: Vector2) -> Vector2:
	return Vector2(m.x / _half * 0.5 + 0.5, 0.5 - m.y / _half * 0.5) * REF


## The bearing's line from its post to the edge of the chart, in REF units.
func _ray(i: int) -> PackedVector2Array:
	var a: Vector2 = _to_ref(_posts[i]["at"])
	var deg: float = deg_to_rad(float(_posts[i]["deg"]))
	var d := Vector2(sin(deg), -cos(deg))
	var far: float = INF
	for axis: int in 2:
		if absf(d[axis]) > 0.0001:
			far = minf(far, ((REF if d[axis] > 0.0 else 0.0) - a[axis]) / d[axis])
	return PackedVector2Array([a, a + d * maxf(far, 0.0)])


## 0 = the box is free of bearings, posts, other words and the chart's edge.
func _crowding(box: Rect2, taken: Array[Rect2], but: int = -1) -> float:
	var bad: float = 0.0
	if not Rect2(8.0, 8.0, REF - 16.0, REF - 16.0).encloses(box):
		bad += 6.0
	for i: int in _posts.size():
		if i == but:
			continue
		var r: PackedVector2Array = _ray(i)
		for s: int in 9:
			var p: Vector2 = box.position + box.size * Vector2(s / 8.0, 0.5)
			var gap: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, r[0], r[1]))
			bad += clampf(1.0 - (gap - box.size.y * 0.5) / 5.0, 0.0, 1.0)
	for t: Rect2 in taken:
		if t.intersects(box):
			bad += 5.0
	return bad


func _place_names() -> void:
	_names.clear()
	var taken: Array[Rect2] = []
	for p: Dictionary in _posts:
		var at: Vector2 = _to_ref(p["at"])
		taken.append(Rect2(at + Vector2(-8.0, -22.0), Vector2(16.0, 26.0)))
	for p: Dictionary in _posts:
		var at: Vector2 = _to_ref(p["at"])
		var w: float = UITheme.face("semibold").get_string_size(str(p["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 4.0
		var box := _free_box(at, Vector2(w, 18.0), [Vector2(13.0, -20.0), Vector2(-13.0 - w, -20.0),
			Vector2(-w * 0.5, 8.0), Vector2(-w * 0.5, -42.0), Vector2(10.0, 4.0), Vector2(-10.0 - w, 4.0)], taken)
		taken.append(box)
		_names.append(box.position)
	var c: Vector2 = _to_ref(_cross)
	var word := Vector2(hand_width(_ferry(), 25.0), 30.0)
	_word_at = _free_box(c, word, [Vector2(20.0, -15.0), Vector2(18.0, -46.0), Vector2(27.0, 13.0), Vector2(-20.0 - word.x, -15.0),
		Vector2(-18.0 - word.x, -46.0), Vector2(-18.0 - word.x, 16.0), Vector2(-word.x * 0.5, 22.0), Vector2(-word.x * 0.5, -52.0)], taken).position
	taken.append(Rect2(_word_at, word).grow(7.0))
	taken.append(Rect2(c - Vector2(16.0, 16.0), Vector2(32.0, 32.0)))
	_taken = taken
	_deg_at.clear()
	for i: int in _posts.size():
		_deg_at.append(_free_stretch(i))


## Where along its line a bearing is written: near the post if there is room, else further out.
func _free_stretch(i: int) -> Vector2:
	var r: PackedVector2Array = _ray(i)
	var d: Vector2 = (r[1] - r[0]).normalized()
	var w: float = hand_width(_deg(i), 17.0)
	var best := Vector2(40.0, -1.0)
	var least: float = INF
	for s: int in range(30, int(r[0].distance_to(r[1]) - w - 6.0), 6):
		for side: float in [-1.0, 1.0]:
			var mid: Vector2 = r[0] + d * (s + w * 0.5) + _above(d) * -side * 11.0
			var half: Vector2 = d.abs() * w * 0.5 + d.orthogonal().abs() * 7.0
			var bad: float = _crowding(Rect2(mid - half, half * 2.0), _taken, i) + s * 0.004 + (0.1 if side > 0.0 else 0.0)
			if bad < least:
				least = bad
				best = Vector2(s, side)
	var at: Vector2 = r[0] + d * (best.x + w * 0.5) + _above(d) * -best.y * 11.0
	_taken.append(Rect2(at - Vector2(20.0, 20.0), Vector2(40.0, 40.0)))
	return best


## Square to a line, on the side that is up for someone reading along it.
static func _above(d: Vector2) -> Vector2:
	var n := Vector2(d.y, -d.x)
	return n if d.x >= 0.0 else -n


func _free_box(at: Vector2, size: Vector2, tries: Array[Vector2], taken: Array[Rect2]) -> Rect2:
	var best := Rect2(at + tries[0], size)
	var least: float = INF
	for i: int in tries.size():
		var box := Rect2(at + tries[i], size)
		var bad: float = _crowding(box, taken) + i * 0.05
		if bad < least:
			least = bad
			best = box
	return best


func _ferry() -> String:
	return tr("Marigold?")


## Depths, thinly over the open water: shallow by the shore, deeper outside.
func _sound_depths() -> void:
	_depths.clear()
	if _soft == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 1907
	const GRID: float = 43.0
	var n: int = int(REF / GRID)
	for j: int in n:
		for i: int in n:
			var p := Vector2(i + 0.5 + rng.randf_range(-0.3, 0.3), j + 0.5 + rng.randf_range(-0.3, 0.3)) * REF / n
			var skip: bool = rng.randf() < 0.2
			var wobble: float = rng.randf_range(-4.0, 4.0)
			var shore: float = _soft.get_pixelv(Vector2i(p / REF * 79.0)).r
			if skip or shore > 0.2:
				continue
			var box := Rect2(p - Vector2(9.0, 7.0), Vector2(18.0, 14.0))
			var clear: bool = _crowding(box, _taken) <= 0.0
			for corner: Vector2 in [p, box.position, box.end, box.position + Vector2(18.0, 0.0), box.position + Vector2(0.0, 14.0)]:
				var cell := Vector2i(corner / REF * _coast.get_width()).clampi(0, _coast.get_width() - 1)
				clear = clear and _coast.get_pixelv(cell).r < 0.2
			if clear:
				_depths.append({"at": p, "text": str(maxi(3, roundi(44.0 - 40.0 * sqrt(clampf(shore * 5.0, 0.0, 1.0)) + wobble)))})


# --- Layout ------------------------------------------------------------------------------

func _layout() -> void:
	var v: Vector2 = _root.size
	if not is_open or v.x < 10.0 or v.y < 10.0:
		return
	# The sheet is 916 x 666 in REF units: the chart's square, its border and the side column.
	_k = minf((v.y - 56.0) / 666.0, (v.x - 24.0) / 916.0)
	var sheet := Rect2(Vector2((v.x - 916.0 * _k) * 0.5, 10.0).round(), (Vector2(916.0, 666.0) * _k).round())
	_sheet.position = sheet.position
	_sheet.size = sheet.size
	_print.position = sheet.position
	_print.size = sheet.size
	_pencil.position = sheet.position
	_pencil.size = sheet.size
	_map.position = (sheet.position + Vector2(30.0, 30.0) * _k).round()
	_map.size = Vector2.ONE * REF * _k
	_ink.size = _map.size
	_tools.position = _map.position
	_tools.size = _map.size
	var m := _sheet.material as ShaderMaterial
	m.set_shader_parameter("px", sheet.size)
	m.set_shader_parameter("k", _k)
	m.set_shader_parameter("chart", Vector4(30.0 / 916.0, 30.0 / 666.0, REF / 916.0, REF / 666.0))
	m.set_shader_parameter("shore", ImageTexture.create_from_image(_soft) if _soft else null)
	var t := _table.material as ShaderMaterial
	t.set_shader_parameter("px", v)
	t.set_shader_parameter("k", _k)
	t.set_shader_parameter("sheet", Vector4(sheet.position.x, sheet.position.y, sheet.size.x, sheet.size.y))
	var under: float = sheet.end.y
	_hint.position = Vector2(0.0, under + 14.0)
	_hint.size = Vector2(v.x, v.y - under - 18.0)
	_seat_plate()
	_print.queue_redraw()
	_map.queue_redraw()
	_redraw()


func _px(size: float) -> int:
	return maxi(roundi(size * _k), 11)


## Printed words, centred on `at` (REF units).
func _type(on: Control, at: Vector2, text: String, size: float, color: Color, weight: String = "medium", tracking: int = 0) -> void:
	var f: Font = UITheme.face(weight, tracking)
	var px: int = _px(size)
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	on.draw_string(f, (at * _k + Vector2(-w * 0.5, px * 0.36)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


# --- Painting the print ------------------------------------------------------------------

func _draw_print() -> void:
	var c: Control = _print
	var k: float = _k
	# The border: a hairline, and a scale of dark and light bars, broken at the graticule.
	var o := Vector2(30.0, 30.0)
	c.draw_rect(Rect2((o - Vector2(9.0, 9.0)) * k, Vector2.ONE * (REF + 18.0) * k), INK, false, maxf(1.6 * k, 1.0))
	c.draw_rect(Rect2((o - Vector2(6.0, 6.0)) * k, Vector2.ONE * (REF + 12.0) * k), INK, false, 1.0)
	c.draw_rect(Rect2(o * k, Vector2.ONE * REF * k), INK, false, 1.0)
	const BARS: int = 24
	var step: float = REF / BARS
	for i: int in BARS:
		if i % 2 == 0:
			for r: Rect2 in [Rect2(o.x + i * step, o.y - 6.0, step, 6.0), Rect2(o.x + i * step, o.y + REF, step, 6.0),
					Rect2(o.x - 6.0, o.y + i * step, 6.0, step), Rect2(o.x + REF, o.y + i * step, 6.0, step)]:
				c.draw_rect(Rect2(r.position * k, r.size * k), INK)
	for i: int in 6:
		var at: float = (i + 0.5) * REF / 6.0
		_type(c, o + Vector2(at, -17.0), String.chr(65 + i), 11.0, SEPIA)
		_type(c, o + Vector2(at, REF + 17.0), String.chr(65 + i), 11.0, SEPIA)
		_type(c, o + Vector2(-18.0, at), str(i + 1), 11.0, SEPIA)
	_draw_title(c, Rect2(664.0, 24.0, 228.0, 124.0))
	_draw_rose(c, Vector2(778.0, 262.0), 78.0)
	_type(c, Vector2(778.0, 392.0), tr("BEARINGS TAKEN"), 12.0, SEPIA, "semibold", 1)
	for i: int in 3:
		var y: float = (438.0 + i * 36.0) * k
		c.draw_line(Vector2(668.0 * k, y), Vector2(888.0 * k, y), Color(SEPIA, 0.45), 1.0)
	_draw_scale(c, Vector2(778.0, 592.0))


func _draw_title(c: Control, box: Rect2) -> void:
	var k: float = _k
	for grow: float in [0.0, -4.0]:
		var b: Rect2 = box.grow(grow)
		var bite: float = 11.0
		var pts := PackedVector2Array()
		# Corners cut in as quarter circles, the plain cartouche of a working chart.
		for q: int in 4:
			var corner: Vector2 = b.position + b.size * [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][q]
			for s: int in 9:
				var a: float = PI * 0.5 * (q + 1) - PI * 0.5 * s / 8.0
				pts.append((corner + Vector2(cos(a), sin(a)) * bite) * k)
		pts.append(pts[0])
		c.draw_polyline(pts, INK, maxf((1.7 if grow == 0.0 else 0.8) * k, 1.0), true)
	var mid: float = box.get_center().x
	var title: PackedStringArray = _two_lines(tr("The islands of Tidewell"))
	var size: float = 27.0
	for line: String in title:
		var w: float = UITheme.face("semibold", 1).get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		size = minf(size, 27.0 * 196.0 / maxf(w, 1.0))
	if title.size() == 2:
		_type(c, Vector2(mid, box.position.y + 32.0), title[0], minf(size, 18.0), INK, "medium", 1)
		_type(c, Vector2(mid, box.position.y + 61.0), title[1], size, INK, "semibold", 1)
	else:
		_type(c, Vector2(mid, box.position.y + 48.0), title[0], size, INK, "semibold", 1)
	c.draw_line(Vector2(mid - 34.0, box.position.y + 83.0) * k, Vector2(mid + 34.0, box.position.y + 83.0) * k, SEPIA, 1.0, true)
	_type(c, Vector2(mid, box.position.y + 101.0), tr("Depths in metres"), 13.0, SEPIA)


## The last word on its own line, the way a chart sets its name large. One word stays one line.
static func _two_lines(text: String) -> PackedStringArray:
	var cut: int = text.rfind(" ")
	return PackedStringArray([text]) if cut < 0 else PackedStringArray([text.left(cut), text.substr(cut + 1)])


func _draw_rose(c: Control, at: Vector2, radius: float) -> void:
	var k: float = _k
	var m: Vector2 = at * k
	var r: float = radius * k
	for f: float in [1.0, 0.94, 0.62]:
		c.draw_arc(m, r * f, 0.0, TAU, 96, INK, maxf(k * (1.2 if f == 1.0 else 0.8), 0.8), true)
	var ticks := PackedVector2Array()
	for d: int in range(0, 360, 5):
		var a := Vector2.from_angle(deg_to_rad(d))
		ticks.append(m + a * r * 0.94)
		ticks.append(m + a * r * (0.80 if d % 30 == 0 else (0.85 if d % 10 == 0 else 0.895)))
	c.draw_multiline(ticks, INK, 1.0, true)
	# Long points over short ones; each has a dark and a light side.
	for ring: int in 3:
		var count: int = [8, 4, 4][ring]
		var long: float = [0.50, 0.62, 0.80][ring]
		var turn: float = [22.5, 45.0, 0.0][ring]
		for i: int in count:
			var a: float = deg_to_rad(turn + i * 360.0 / count - 90.0)
			var tip: Vector2 = m + Vector2.from_angle(a) * r * long
			var half: float = PI / (8.0 if ring == 0 else 4.0)
			var waist: float = r * [0.24, 0.17, 0.17][ring]
			var left: Vector2 = m + Vector2.from_angle(a - half) * waist
			var right: Vector2 = m + Vector2.from_angle(a + half) * waist
			c.draw_colored_polygon(PackedVector2Array([m, left, tip]), Color(0.88, 0.80, 0.65))
			c.draw_colored_polygon(PackedVector2Array([m, tip, right]), INK if ring != 1 else SEPIA)
			c.draw_polyline(PackedVector2Array([m, left, tip, right, m]), INK, maxf(0.8 * k, 0.8), true)
	c.draw_circle(m, 3.0 * k, Color(0.88, 0.80, 0.65), true, -1.0, true)
	c.draw_arc(m, 3.0 * k, 0.0, TAU, 20, INK, 1.0, true)
	_type(c, at + Vector2(0.0, -radius - 12.0), tr("N", "compass"), 19.0, INK, "bold")
	_type(c, at + Vector2(radius + 13.0, 0.0), "90", 11.0, SEPIA)
	_type(c, at + Vector2(0.0, radius + 11.0), "180", 11.0, SEPIA)
	_type(c, at + Vector2(-radius - 15.0, 0.0), "270", 11.0, SEPIA)


func _draw_scale(c: Control, at: Vector2) -> void:
	var k: float = _k
	# The longest round distance that fits the column.
	var metres: float = 100.0
	for m: float in [200.0, 500.0, 1000.0, 2000.0, 5000.0]:
		if m / (_half * 2.0) * REF <= 190.0:
			metres = m
	var w: float = metres / (_half * 2.0) * REF
	var x: float = at.x - w * 0.5
	for i: int in 5:
		var r := Rect2(Vector2(x + i * w / 5.0, at.y) * k, Vector2(w / 5.0, 5.0) * k)
		c.draw_rect(r, INK, i % 2 == 0, -1.0 if i % 2 == 0 else 1.0)
	c.draw_rect(Rect2(Vector2(x, at.y) * k, Vector2(w, 5.0) * k), INK, false, 1.0)
	_type(c, Vector2(x, at.y + 18.0), "0", 12.0, INK)
	_type(c, Vector2(x + w, at.y + 18.0), tr("%d m") % int(metres), 12.0, INK)


func _draw_map() -> void:
	var c: Control = _map
	var k: float = _k
	var grow := Transform2D(0.0, Vector2.ONE * k, 0.0, Vector2.ZERO)
	var grid := PackedVector2Array()
	for i: int in range(1, 6):
		var at: float = i * REF / 6.0
		grid.append_array([Vector2(at, 0.0), Vector2(at, REF), Vector2(0.0, at), Vector2(REF, at)])
	c.draw_multiline(grow * grid, Color(SEPIA, 0.30), 1.0)
	for i: int in _land.size():
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _land_tris[i], grow * _land[i], PackedColorArray([LAND]))
	for lake: PackedVector2Array in _lakes:
		c.draw_colored_polygon(grow * lake, Color(0.76, 0.76, 0.65, 0.9))
	if not _hatch.is_empty():
		c.draw_multiline(grow * _hatch, Color(INK, 0.55), maxf(0.7 * k, 0.7), true)
	for ring: PackedVector2Array in _lines_out:
		c.draw_polyline(grow * ring, Color(INK, 0.6), maxf(0.7 * k, 0.7), true)
	for shore: PackedVector2Array in _land + _lakes:
		var line: PackedVector2Array = grow * shore
		line.append(line[0])
		c.draw_polyline(line, INK, maxf(1.15 * k, 1.0), true)
	var lean := FontVariation.new()  # water is lettered in italics
	lean.base_font = UITheme.face("regular")
	lean.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.22, 1.0), Vector2.ZERO)
	for d: Dictionary in _depths:
		var px: int = _px(11.0)
		var w: float = lean.get_string_size(str(d["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		c.draw_string(lean, ((d["at"] as Vector2) * k + Vector2(-w * 0.5, px * 0.36)).round(), str(d["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(SEPIA, 0.72))
	for i: int in _posts.size():
		_draw_tower(c, _to_ref(_posts[i]["at"]))
		var f: Font = UITheme.face("semibold")
		var px: int = _px(15.0)
		# Small screens keep the letters readable, so a name can be wider than its place: it then
		# grows away from its tower.
		var over: float = f.get_string_size(str(_posts[i]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x - f.get_string_size(str(_posts[i]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x * k
		var lean_to: float = clampf((_to_ref(_posts[i]["at"]).x - _names[i].x) / 60.0, 0.0, 1.0)
		var at: Vector2 = ((_names[i] + Vector2(2.0, 14.5)) * k - Vector2(over * lean_to, 0.0)).round()
		c.draw_string_outline(f, at, str(_posts[i]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(roundi(6.0 * k), 4), Color(0.875, 0.755, 0.56, 0.94))
		c.draw_string(f, at, str(_posts[i]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)


## A lookout: legs, a railed deck, a hut with a pointed roof. Its foot is the exact place.
func _draw_tower(c: Control, foot: Vector2) -> void:
	var g := Transform2D(0.0, Vector2.ONE * _k, 0.0, foot * _k)
	var w: float = maxf(1.3 * _k, 1.0)
	c.draw_colored_polygon(g * PackedVector2Array([Vector2(-7, 1), Vector2(-5, -12), Vector2(-5, -18), Vector2(0, -24), Vector2(5, -18), Vector2(5, -12), Vector2(7, 1)]), Color(0.90, 0.82, 0.66))
	c.draw_multiline(g * PackedVector2Array([Vector2(-5.5, 0), Vector2(-3, -11), Vector2(5.5, 0), Vector2(3, -11), Vector2(-4.6, -4), Vector2(3.7, -8), Vector2(4.6, -4), Vector2(-3.7, -8)]), INK, w, true)
	c.draw_line(g * Vector2(-6, -11), g * Vector2(6, -11), INK, w * 1.3, true)
	c.draw_rect(Rect2(g * Vector2(-3.4, -17), Vector2(6.8, 6) * _k), INK, false, w)
	c.draw_colored_polygon(g * PackedVector2Array([Vector2(-5.6, -17), Vector2(0, -23), Vector2(5.6, -17)]), Color(0.55, 0.20, 0.13))
	c.draw_polyline(g * PackedVector2Array([Vector2(-5.6, -17), Vector2(0, -23), Vector2(5.6, -17), Vector2(-5.6, -17)]), INK, w, true)
	c.draw_circle(g * Vector2.ZERO, 2.2 * _k, INK, true, -1.0, true)


# --- Pencil ------------------------------------------------------------------------------

## How much of line i is drawn, and how much of its bearing is written.
func _progress(i: int) -> Vector2:
	if i < _shown - 1 or _state != INKING:
		return Vector2.ONE
	if Settings.reduced_motion:
		return Vector2.ONE
	return Vector2(smoothstep(0.55, 1.45, _t), clampf((_t - 1.45) / 0.4, 0.0, 1.0))


func _lead(i: int) -> Color:
	var fresh: bool = _state == INKING and i == _shown - 1 and Settings.reduced_motion
	return Color(LEAD, LEAD.a * (clampf(_t / 0.5, 0.0, 1.0) if fresh else 1.0))


func _draw_ink() -> void:
	var c: Control = _ink
	var k: float = _k
	for i: int in _shown:
		var r: PackedVector2Array = _ray(i)
		var p: Vector2 = _progress(i)
		var col: Color = _lead(i)
		if p.x > 0.0:
			pencil_line(c, r[0] * k, r[0].lerp(r[1], p.x) * k, col, maxf(1.6 * k, 1.2))
		if p.y > 0.0:
			var d: Vector2 = (r[1] - r[0]).normalized()
			var text: String = _deg(i)
			var size: float = 17.0
			var w: float = hand_width(text, size)
			var at: Vector2 = r[0] + d * _deg_at[i].x + _above(d) * (4.5 if _deg_at[i].y < 0.0 else -18.5)
			# Written along the line, never upside down; level beside a steep one.
			if absf(d.x) < 0.35:
				at = r[0] + d * (_deg_at[i].x + w * 0.5) + Vector2(7.0, 6.0)
				d = Vector2.RIGHT
			elif d.x < 0.0:
				at += d * w
				d = -d
			hand(c, text, at * k, size * k, d.angle(), p.y, col)
	if _ringed:
		var m: Vector2 = _to_ref(_cross) * k
		var calm: bool = Settings.reduced_motion or _state != RINGING
		var turn: float = 1.0 if calm else smoothstep(0.0, RING_S, _t)
		var pts := PackedVector2Array()
		for s: int in 60:
			var a: float = s / 59.0
			if a > turn:
				break
			# A hand's ring: not quite round, and its end runs past its start.
			pts.append(m + Vector2.from_angle(-2.2 + a * TAU * 1.07) * (13.0 + 1.1 * sin(a * 7.0) + 1.2 * a) * k)
		if pts.size() > 1:
			c.draw_polyline(pts, LEAD, maxf(1.9 * k, 1.4), true)
		c.draw_circle(m, 1.8 * k, LEAD, true, -1.0, true)
		hand(c, _ferry(), (_word_at + Vector2(0.0, 23.0)) * k, 25.0 * k, -0.05, 1.0 if calm else clampf((_t - RING_S) / NAME_S, 0.0, 1.0), LEAD)


func _deg(i: int) -> String:
	return "%d°" % posmod(roundi(float(_posts[i]["deg"])), 360)


## The list in the side column, filled in by hand as the bearings come home.
func _draw_notes() -> void:
	for i: int in mini(_shown, 3):
		var p: float = _progress(i).y
		if p <= 0.0:
			continue
		var y: float = 431.0 + i * 36.0
		var name_: String = str(_posts[i]["name"])
		var deg: String = _deg(i)
		var room: float = 208.0 - hand_width(deg, 20.0) - 14.0
		var size: float = minf(20.0, 20.0 * room / maxf(hand_width(name_, 20.0), 1.0))
		hand(_pencil, name_, Vector2(672.0, y) * _k, size * _k, 0.0, p, _lead(i))
		hand(_pencil, deg, Vector2(886.0 - hand_width(deg, 20.0), y) * _k, 20.0 * _k, 0.0, p, _lead(i))


## A pencil's stroke: a firm core with a softer, slightly wandering edge.
static func pencil_line(c: CanvasItem, a: Vector2, b: Vector2, col: Color, width: float) -> void:
	c.draw_line(a, b, Color(col, col.a * 0.22), width * 2.1, true)
	c.draw_line(a, b, col, width, true)


# --- Handwriting -------------------------------------------------------------------------

## Single strokes for a pencil: x right, y up, 100 = a capital's height. The repo has no written
## face, and a drawn stroke can also be written before the player's eyes.
const HAND: Dictionary = {
	"A": [[2, 0, 18, 46, 34, 98], [34, 98, 44, 50, 56, 0], [12, 34, 30, 36, 50, 33]],
	"B": [[10, 98, 9, 50, 8, 0], [10, 96, 38, 98, 44, 76, 32, 56, 10, 52], [10, 52, 42, 50, 52, 24, 36, 2, 8, 0]],
	"C": [[54, 80, 40, 98, 18, 88, 5, 50, 14, 10, 36, 0, 56, 16]],
	"D": [[10, 98, 9, 50, 8, 0], [10, 97, 42, 90, 58, 52, 42, 10, 8, 0]],
	"E": [[46, 96, 28, 97, 10, 97], [10, 97, 9, 50, 9, 1], [9, 1, 28, 1, 48, 4], [10, 51, 24, 52, 38, 52]],
	"F": [[46, 96, 28, 97, 10, 97], [10, 97, 9, 50, 9, 0], [10, 50, 24, 51, 38, 51]],
	"G": [[54, 80, 40, 98, 18, 88, 5, 50, 14, 10, 36, 0, 54, 14], [54, 14, 55, 28, 55, 42], [55, 42, 46, 42, 34, 41]],
	"H": [[9, 98, 9, 50, 8, 0], [54, 98, 53, 50, 54, 0], [9, 50, 30, 52, 53, 51]],
	"I": [[10, 98, 9, 50, 9, 0]],
	"J": [[34, 98, 34, 50, 32, 14, 18, 0, 3, 12]],
	"K": [[9, 98, 9, 50, 8, 0], [48, 96, 28, 66, 10, 46], [22, 57, 36, 28, 54, 0]],
	"L": [[11, 98, 9, 50, 9, 2], [9, 2, 26, 1, 46, 4]],
	"M": [[4, 0, 10, 50, 16, 98], [16, 98, 28, 56, 40, 22], [40, 22, 54, 60, 68, 98], [68, 98, 73, 50, 80, 0]],
	"N": [[8, 0, 9, 50, 10, 98], [10, 98, 30, 50, 52, 2], [52, 2, 53, 50, 56, 98]],
	"O": [[34, 98, 12, 84, 5, 46, 16, 8, 36, 0, 56, 20, 60, 58, 48, 90, 34, 98]],
	"P": [[10, 98, 9, 50, 8, 0], [10, 96, 38, 98, 48, 74, 36, 50, 10, 46]],
	"Q": [[34, 98, 12, 84, 5, 46, 16, 8, 36, 0, 56, 20, 60, 58, 48, 90, 34, 98], [38, 22, 50, 8, 62, -6]],
	"R": [[10, 98, 9, 50, 8, 0], [10, 96, 38, 98, 47, 76, 36, 54, 10, 49], [26, 50, 40, 26, 54, 0]],
	"S": [[46, 84, 32, 98, 12, 90, 9, 68, 28, 52, 46, 34, 42, 8, 22, 0, 4, 14]],
	"T": [[2, 96, 28, 98, 56, 97], [30, 97, 28, 50, 28, 0]],
	"U": [[8, 98, 7, 40, 16, 6, 32, 0, 48, 14, 53, 98]],
	"V": [[3, 98, 16, 46, 28, 0], [28, 0, 42, 48, 55, 98]],
	"W": [[3, 98, 12, 48, 20, 0], [20, 0, 32, 40, 42, 70], [42, 70, 50, 34, 60, 0], [60, 0, 72, 50, 82, 98]],
	"X": [[5, 98, 28, 50, 52, 0], [50, 98, 26, 48, 3, 0]],
	"Y": [[3, 98, 16, 72, 28, 50], [54, 98, 36, 60, 24, 0]],
	"Z": [[5, 96, 28, 97, 50, 97], [50, 97, 26, 48, 4, 2], [4, 2, 28, 1, 52, 4]],
	"a": [[41, 42, 26, 50, 8, 38, 5, 12, 18, 0, 34, 14, 42, 46], [42, 46, 40, 15, 47, 1, 56, 6]],
	"b": [[10, 98, 8, 50, 8, 4], [8, 30, 22, 48, 38, 40, 40, 14, 26, 0, 8, 6]],
	"c": [[40, 40, 28, 50, 10, 40, 5, 16, 18, 0, 40, 8]],
	"d": [[40, 40, 25, 49, 7, 36, 5, 10, 18, 0, 34, 14, 42, 48], [47, 98, 42, 50, 42, 8, 54, 4]],
	"e": [[7, 24, 26, 28, 40, 34, 32, 49, 14, 44, 5, 20, 18, 0, 42, 8]],
	"f": [[36, 90, 26, 98, 16, 84, 15, 40, 14, 0], [3, 48, 16, 50, 32, 50]],
	"g": [[41, 42, 25, 50, 7, 37, 5, 14, 18, 2, 34, 16, 42, 46], [42, 46, 41, 4, 34, -28, 17, -37, 4, -26]],
	"h": [[10, 98, 8, 50, 8, 0], [8, 28, 22, 48, 36, 42, 38, 20, 40, 0]],
	"i": [[7, 48, 6, 16, 12, 0, 21, 5], [9, 70, 10, 73]],
	"j": [[16, 48, 16, 0, 10, -30, -4, -30], [18, 70, 19, 73]],
	"k": [[10, 98, 8, 50, 8, 0], [36, 48, 22, 32, 9, 22], [18, 28, 28, 12, 42, 0]],
	"l": [[9, 98, 6, 40, 9, 4, 20, 3]],
	"m": [[7, 48, 8, 24, 7, 0], [8, 28, 20, 48, 32, 40, 33, 0], [33, 28, 46, 48, 57, 40, 60, 0]],
	"n": [[7, 48, 8, 24, 7, 0], [8, 28, 22, 48, 36, 42, 38, 20, 40, 0]],
	"o": [[23, 49, 7, 36, 6, 10, 21, 0, 38, 13, 38, 37, 23, 49]],
	"p": [[7, 48, 7, 0, 5, -36], [8, 30, 22, 48, 38, 40, 40, 14, 26, 0, 8, 8]],
	"q": [[41, 42, 25, 50, 7, 37, 5, 12, 18, 0, 34, 14, 42, 46], [42, 46, 40, 0, 42, -36]],
	"r": [[6, 48, 8, 24, 8, 0], [8, 28, 18, 45, 33, 45]],
	"s": [[34, 42, 22, 50, 8, 42, 14, 28, 32, 20, 30, 4, 16, 0, 4, 7]],
	"t": [[16, 82, 13, 40, 16, 4, 32, 4], [2, 50, 16, 51, 32, 52]],
	"u": [[7, 48, 6, 18, 16, 0, 32, 10, 40, 46], [40, 46, 39, 14, 48, 2]],
	"v": [[4, 48, 12, 22, 20, 0], [20, 0, 30, 24, 38, 48]],
	"w": [[4, 48, 10, 22, 17, 0], [17, 0, 26, 20, 32, 38], [32, 38, 38, 16, 45, 0], [45, 0, 54, 24, 60, 48]],
	"x": [[5, 48, 20, 24, 38, 0], [37, 48, 20, 22, 3, 0]],
	"y": [[6, 48, 7, 20, 18, 6, 32, 14, 40, 48], [40, 48, 36, -8, 24, -36, 6, -30]],
	"z": [[5, 47, 20, 48, 36, 47], [36, 47, 20, 24, 4, 2], [4, 2, 20, 1, 38, 3]],
	"0": [[24, 80, 8, 62, 6, 22, 21, 0, 38, 20, 38, 60, 24, 80]],
	"1": [[6, 60, 14, 69, 22, 80], [22, 80, 19, 40, 18, 0]],
	"2": [[6, 62, 17, 80, 34, 74, 34, 52, 17, 22, 4, 2], [4, 2, 20, 4, 42, 2]],
	"3": [[7, 71, 22, 80, 36, 66, 29, 49, 16, 43], [16, 43, 34, 38, 38, 16, 23, 0, 5, 8]],
	"4": [[27, 80, 15, 52, 4, 27], [4, 27, 22, 26, 44, 28], [34, 52, 32, 20, 31, -4]],
	"5": [[13, 78, 11, 62, 9, 45], [9, 45, 26, 49, 38, 32, 32, 8, 17, 0, 4, 7], [13, 78, 24, 79, 38, 78]],
	"6": [[34, 78, 15, 56, 6, 24, 17, 1, 34, 8, 36, 28, 22, 39, 8, 26]],
	"7": [[5, 76, 20, 78, 40, 77], [40, 77, 24, 40, 16, 0]],
	"8": [[34, 68, 21, 80, 9, 66, 20, 46, 36, 22, 22, 0, 7, 14, 18, 40, 34, 60, 34, 68]],
	"9": [[36, 62, 24, 80, 8, 66, 11, 47, 26, 42, 36, 62], [37, 68, 35, 30, 28, 0]],
	"?": [[6, 78, 17, 98, 36, 94, 40, 74, 25, 52, 21, 28], [20, 3, 21, 6]],
	"°": [[13, 84, 5, 75, 11, 64, 21, 69, 21, 80, 13, 84]],
	"'": [[8, 98, 7, 88, 5, 80]],
	"-": [[5, 34, 16, 35, 28, 35]],
	".": [[6, 2, 7, 5]],
	" ": [],
}
static var _strokes: Dictionary = {}


## The strokes of one letter, rounded: [PackedVector2Array ...]
static func _letter(ch: String) -> Array:
	if not _strokes.has(ch):
		var out: Array[PackedVector2Array] = []
		for flat: Array in HAND[ch]:
			var pts := PackedVector2Array()
			for i: int in range(0, flat.size(), 2):
				pts.append(Vector2(flat[i] + flat[i + 1] * 0.13, -flat[i + 1]) / 100.0)
			var soft := PackedVector2Array()
			for i: int in pts.size() - 1:
				for s: int in 5:
					soft.append(pts[i].cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], s / 5.0))
			soft.append(pts[-1])
			out.append(soft)
		_strokes[ch] = out
	return _strokes[ch]


static func _by_hand(text: String) -> bool:
	for ch: String in text:
		if not HAND.has(ch):
			return false
	return true


static func _advance(ch: String) -> float:
	var w: float = 0.14
	for flat: Array in HAND[ch]:
		for i: int in range(0, flat.size(), 2):
			w = maxf(w, flat[i] / 100.0)
	return w + 0.11


static func hand_width(text: String, size: float) -> float:
	if not _by_hand(text):
		return UITheme.face("medium").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(roundi(size), 11)).x
	var w: float = 0.0
	for ch: String in text:
		w += _advance(ch)
	return w * size


## Pencil writing from `at` (the baseline's start), `size` = a capital's height, `part` = how much
## of it is written. Letters without strokes (other scripts) are set in the interface face.
static func hand(c: CanvasItem, text: String, at: Vector2, size: float, angle: float, part: float, col: Color) -> void:
	var turn := Transform2D(angle, at)
	if not _by_hand(text):
		c.draw_set_transform_matrix(turn)
		c.draw_string(UITheme.face("medium"), Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(roundi(size), 11), Color(col, col.a * part))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var ink: float = part * text.length()
	var x: float = 0.0
	for n: int in text.length():
		if ink <= n:
			break
		var strokes: Array = _letter(text[n])
		var left: float = minf(ink - n, 1.0) * strokes.size()
		# The line sways a little, so two equal letters are not a stamp.
		var g: Transform2D = turn * Transform2D(0.03 * sin(n * 2.7), Vector2(size, size), 0.0, Vector2(x * size, sin(n * 1.9) * size * 0.025))
		for s: int in strokes.size():
			var pts: PackedVector2Array = strokes[s]
			var many: int = clampi(ceili(pts.size() * (left - s)), 0, pts.size())
			if many >= 2:
				c.draw_polyline(g * pts.slice(0, many), col, maxf(size * 0.075, 1.25), true)
		x += _advance(text[n])


# --- Ruler, pencil, dividers -------------------------------------------------------------

func _draw_tools() -> void:
	if _state == INKING and _shown > 0 and not Settings.reduced_motion:
		_draw_ruling()
	if _tools_a > 0.0:
		_draw_dividers(_to_ref(_pin) * _k, _tools_a)


## The parallel ruler walks in, the pencil runs along its edge, and both leave again.
func _draw_ruling() -> void:
	var c: Control = _tools
	var k: float = _k
	var r: PackedVector2Array = _ray(_shown - 1)
	var d: Vector2 = (r[1] - r[0]).normalized()
	var side: Vector2 = d.orthogonal()
	# It lies on the side away from the written bearing, so that is never covered.
	if side.y < 0.0:
		side = -side
	var here: float = smoothstep(0.0, 0.5, _t) - smoothstep(1.5, INK_S, _t)
	var a: float = clampf(here * 2.5, 0.0, 1.0)
	var far: float = r[0].distance_to(r[1])
	var mid: Vector2 = (r[0] + d * far * 0.5 + side * (1.6 + (1.0 - here) * 190.0)) * k
	# The back half follows the front half: it opens on the way and closes on the line.
	var open_: float = 5.0 + 26.0 * sin(PI * clampf(here, 0.0, 1.0))
	var g := Transform2D(d * k, side * k, mid)
	var half: float = far * 0.5 + 16.0
	for lift: float in [5.0, 3.0]:
		var s := Transform2D(d * k, side * k, mid + Vector2(2.0, lift + 2.0) * k)
		_quad(c, s, Rect2(-half - 1.0, 0.0, half * 2.0 + 2.0, 58.0 + open_), Color(0.10, 0.05, 0.02, 0.13 * a))
	var slip: float = 14.0 * sin(PI * here)
	for bar: int in 2:
		var y: float = bar * (27.0 + open_)
		var x: float = -half + bar * slip
		_board(c, g, Rect2(x, y, half * 2.0, 27.0), a)
	for e: float in [-0.62, 0.62]:
		var p: Vector2 = Vector2(e * half, 13.5)
		var q: Vector2 = Vector2(e * half + slip + 22.0, 40.5 + open_)
		_rod(c, g * p, g * q, 4.2 * k, 4.2 * k, a)
		for m: Vector2 in [p, q]:
			_knob(c, g * m, 5.0 * k, a)
	var go: float = smoothstep(0.55, 1.45, _t)
	var show: float = smoothstep(0.35, 0.55, _t) - smoothstep(1.5, 1.75, _t)
	if show > 0.0:
		var lift: float = (1.0 - show) * 26.0
		_draw_pencil(c, (r[0].lerp(r[1], go) + Vector2(lift * 0.6, -lift)) * k, show)


func _quad(c: Control, g: Transform2D, r: Rect2, col: Color) -> void:
	c.draw_colored_polygon(g * PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), col)


## One half of the ruler: ebony with a bevelled front edge and a scale cut into it.
func _board(c: Control, g: Transform2D, r: Rect2, a: float) -> void:
	var x0: float = r.position.x
	var x1: float = r.end.x
	var stops: Array[float] = [0.0, 0.06, 0.24, 0.27, 0.80, 0.95, 1.0]
	var tones: Array[Color] = [Color(0.36, 0.25, 0.17), Color(0.27, 0.17, 0.11), Color(0.23, 0.14, 0.09), Color(0.14, 0.085, 0.055),
		Color(0.20, 0.12, 0.075), Color(0.15, 0.09, 0.055), Color(0.07, 0.04, 0.025)]
	for i: int in stops.size() - 1:
		var y0: float = r.position.y + r.size.y * stops[i]
		var y1: float = r.position.y + r.size.y * stops[i + 1]
		var ca := Color(tones[i], a)
		var cb := Color(tones[i + 1], a)
		c.draw_polygon(g * PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]), PackedColorArray([ca, ca, cb, cb]))
	var cuts := PackedVector2Array()
	var n: int = int((r.size.x - 16.0) / 6.0)
	for i: int in n + 1:
		var x: float = x0 + 8.0 + i * 6.0
		cuts.append(g * Vector2(x, r.position.y + 1.4))
		cuts.append(g * Vector2(x, r.position.y + (6.2 if i % 5 == 0 else 4.0)))
	c.draw_multiline(cuts, Color(0.86, 0.76, 0.56, 0.62 * a), maxf(0.7 * _k, 0.7), true)
	c.draw_polyline(g * PackedVector2Array([Vector2(x0, r.position.y), Vector2(x1, r.position.y), Vector2(x1, r.end.y), Vector2(x0, r.end.y), Vector2(x0, r.position.y)]), Color(0.05, 0.03, 0.02, 0.7 * a), 1.0, true)


## A round brass (or steel) rod seen from above: light runs along its upper side.
func _rod(c: Control, p: Vector2, q: Vector2, w0: float, w1: float, a: float, steel: bool = false) -> void:
	var n: Vector2 = (q - p).orthogonal().normalized()
	if n.y > 0.0 or (n.y == 0.0 and n.x > 0.0):
		n = -n  # towards the lamp
	var stops: Array[float] = [0.5, 0.30, 0.12, -0.18, -0.5]
	var tones: Array[Color] = [Color(0.56, 0.40, 0.16), Color(0.99, 0.87, 0.55), Color(0.84, 0.64, 0.29), Color(0.55, 0.37, 0.13), Color(0.25, 0.15, 0.05)]
	if steel:
		tones = [Color(0.48, 0.49, 0.50), Color(0.94, 0.95, 0.95), Color(0.70, 0.72, 0.74), Color(0.42, 0.44, 0.46), Color(0.18, 0.18, 0.19)]
	for i: int in stops.size() - 1:
		var ca := Color(tones[i], a)
		var cb := Color(tones[i + 1], a)
		c.draw_polygon(PackedVector2Array([p + n * w0 * stops[i], q + n * w1 * stops[i], q + n * w1 * stops[i + 1], p + n * w0 * stops[i + 1]]), PackedColorArray([ca, ca, cb, cb]))
	c.draw_line(p + n * w0 * 0.5, q + n * w1 * 0.5, Color(0.22, 0.14, 0.06, 0.55 * a), 1.0, true)
	c.draw_line(p - n * w0 * 0.5, q - n * w1 * 0.5, Color(0.14, 0.08, 0.03, 0.75 * a), 1.0, true)


func _knob(c: Control, at: Vector2, r: float, a: float) -> void:
	c.draw_circle(at, r, Color(0.24, 0.15, 0.05, a), true, -1.0, true)
	c.draw_circle(at, r * 0.88, Color(0.66, 0.47, 0.19, a), true, -1.0, true)
	c.draw_circle(at - Vector2(0.10, 0.12) * r, r * 0.66, Color(0.83, 0.65, 0.31, a), true, -1.0, true)
	c.draw_circle(at - Vector2(0.24, 0.28) * r, r * 0.30, Color(0.98, 0.88, 0.60, a), true, -1.0, true)


func _draw_pencil(c: Control, tip: Vector2, a: float) -> void:
	var k: float = _k
	var d := Vector2(0.56, -0.83).normalized()
	var n: Vector2 = d.orthogonal()
	var w: float = 5.0 * k
	var p1: Vector2 = tip + d * 5.0 * k
	var p2: Vector2 = tip + d * 21.0 * k
	var p3: Vector2 = tip + d * 158.0 * k
	var off := Vector2(9.0, 7.0) * k
	c.draw_colored_polygon(PackedVector2Array([tip, p2 + off * 0.3 + n * w, p3 + off * 1.8 + n * w, p3 + off * 1.8 - n * w, p2 + off * 0.3 - n * w]), Color(0.10, 0.05, 0.02, 0.22 * a))
	# Cut cone, then three faces of green lacquer, then the bare end.
	c.draw_polygon(PackedVector2Array([p1 + n * w * 0.26, p2 + n * w, p2 - n * w, p1 - n * w * 0.26]), PackedColorArray([Color(0.70, 0.50, 0.30, a), Color(0.72, 0.52, 0.31, a), Color(0.93, 0.76, 0.52, a), Color(0.88, 0.70, 0.46, a)]))
	c.draw_colored_polygon(PackedVector2Array([tip, p1 + n * w * 0.26, p1 - n * w * 0.26]), Color(0.10, 0.10, 0.12, a))
	var faces: Array[Color] = [Color(0.05, 0.17, 0.12), Color(0.09, 0.29, 0.20), Color(0.17, 0.42, 0.30)]
	var cut: Array[float] = [1.0, 0.36, -0.42, -1.0]
	for i: int in 3:
		c.draw_colored_polygon(PackedVector2Array([p2 + n * w * cut[i], p3 + n * w * cut[i], p3 + n * w * cut[i + 1], p2 + n * w * cut[i + 1]]), Color(faces[i], a))
	c.draw_line(p2 - n * w * 0.5, p3 - n * w * 0.5, Color(0.62, 0.80, 0.70, 0.55 * a), maxf(0.9 * k, 0.8), true)
	var p4: Vector2 = tip + d * 149.0 * k
	c.draw_colored_polygon(PackedVector2Array([p4 + n * w, p3 + n * w, p3 - n * w, p4 - n * w]), Color(0.78, 0.62, 0.33, a))
	c.draw_polyline(PackedVector2Array([p1 + n * w * 0.26, p2 + n * w, p3 + n * w, p3 - n * w, p2 - n * w, p1 - n * w * 0.26]), Color(0.05, 0.05, 0.04, 0.6 * a), 1.0, true)


## Brass dividers, closed, so both points stand on one spot. They lean to the upper right and leave
## the chart round their points free.
func _draw_dividers(at: Vector2, a: float) -> void:
	var c: Control = _tools
	var k: float = _k
	var lift: float = (1.0 - _press) * 5.0 + (1.0 - a) * 30.0
	var tip: Vector2 = at + Vector2(0.0, -lift) * k
	var d := Vector2(0.50, -0.866)
	var n: Vector2 = d.orthogonal()  # left of the way up
	var top: Vector2 = tip + d * 132.0 * k
	# A fine ring on the paper shows exactly where the points will stand.
	c.draw_arc(at, 9.0 * k, 0.0, TAU, 40, Color(0.50, 0.12, 0.07, 0.75 * a * (1.0 - _press)), maxf(1.1 * k, 1.0), true)
	c.draw_circle(at, 1.6 * k, Color(0.50, 0.12, 0.07, 0.9 * a * (1.0 - _press)), true, -1.0, true)
	var fall := Vector2(0.9, 0.62)
	for soft: float in [1.0, 1.8]:
		var s0: Vector2 = at + fall * lift * 0.5 * k
		var s1: Vector2 = s0 + d * 126.0 * k + fall * 26.0 * k
		c.draw_colored_polygon(PackedVector2Array([s0, s1 + n * 7.0 * soft * k, s1 - n * 7.0 * soft * k]), Color(0.10, 0.05, 0.02, 0.15 * a))
		c.draw_circle(s1, 9.0 * soft * k, Color(0.10, 0.05, 0.02, 0.12 * a), true, -1.0, true)
	for side: float in [-1.0, 1.0]:
		var foot: Vector2 = tip + n * side * 0.7 * k
		var knee: Vector2 = tip + d * 46.0 * k + n * side * 4.4 * k
		var hip: Vector2 = top + n * side * 3.6 * k
		_rod(c, foot, knee, 0.9 * k, 3.6 * k, a, true)
		_rod(c, knee - d * 3.0 * k, hip, 6.6 * k, 7.4 * k, a)
		_rod(c, knee - d * 4.0 * k, knee + d * 3.0 * k, 8.2 * k, 8.2 * k, a)
	_rod(c, top + d * 6.0 * k, top + d * 25.0 * k, 5.4 * k, 6.4 * k, a)
	for i: int in 3:
		var g: Vector2 = top + d * (14.0 + i * 4.0) * k
		c.draw_line(g + n * 3.0 * k, g - n * 3.0 * k, Color(0.25, 0.15, 0.05, 0.6 * a), 1.0, true)
	_knob(c, top, 10.5 * k, a)
	c.draw_line(top + Vector2(-3.6, 2.4) * k, top + Vector2(3.6, -2.4) * k, Color(0.25, 0.15, 0.05, 0.85 * a), maxf(1.6 * k, 1.2), true)
